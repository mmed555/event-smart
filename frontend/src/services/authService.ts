import { AxiosError } from 'axios';
import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import { Role, UserProfile } from '../types';
import { DEFAULT_ATTENDEE_USER } from '../mock/data';

export interface LoginCredentials {
  email: string;
  password: string;
}

export interface RegisterPayload {
  email: string;
  password: string;
  name: string;
  phone?: string;
  /** Public registration roles only (admin is seeded, not self-served). */
  role: Exclude<Role, 'admin'>;
}

export interface AuthResponseData {
  user: UserProfile;
  token: string;
  refreshToken: string;
}

export interface RegisterResponseData {
  message: string;
}

const ROLE_TO_API: Record<Exclude<Role, 'admin'>, 'ATTENDEE' | 'ORGANIZER' | 'VENDOR'> = {
  attendee: 'ATTENDEE',
  organizer: 'ORGANIZER',
  vendor: 'VENDOR',
};

export function getApiErrorMessage(error: unknown, fallback: string): string {
  if (error instanceof AxiosError) {
    const apiMessage = error.response?.data?.error?.message;
    if (typeof apiMessage === 'string' && apiMessage.trim()) return apiMessage;
  }
  if (error instanceof Error && error.message) return error.message;
  return fallback;
}

function persistSession(data: AuthResponseData): void {
  localStorage.setItem('eviq-jwt-token', data.token);
  localStorage.setItem('eviq-refresh-token', data.refreshToken);
  localStorage.setItem('eviq-user-profile', JSON.stringify(data.user));
  localStorage.removeItem('eviq-auth');
}

export const authService = {
  /**
   * User login with backend integration and mock fallback
   */
  async login(credentials: LoginCredentials): Promise<AuthResponseData> {
    try {
      const response = await apiClient.post<ApiResponse<AuthResponseData>>('/auth/login', {
        email: credentials.email.trim(),
        password: credentials.password,
      });
      if (response.data.success && response.data.data) {
        persistSession(response.data.data);
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Login failed');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const fallbackUser: UserProfile = {
          ...DEFAULT_ATTENDEE_USER,
          email: credentials.email || DEFAULT_ATTENDEE_USER.email,
        };
        const fallbackToken = `mock-jwt-${Date.now()}`;
        const data: AuthResponseData = {
          user: fallbackUser,
          token: fallbackToken,
          refreshToken: `mock-refresh-${Date.now()}`,
        };
        persistSession(data);
        return data;
      }
      throw error;
    }
  },

  /**
   * Public registration. Account stays PENDING_VERIFICATION until email verify.
   */
  async register(payload: RegisterPayload): Promise<RegisterResponseData> {
    try {
      const response = await apiClient.post<ApiResponse<RegisterResponseData>>('/auth/register', {
        email: payload.email.trim(),
        password: payload.password,
        name: payload.name.trim(),
        ...(payload.phone ? { phone: payload.phone.trim() } : {}),
        role: ROLE_TO_API[payload.role],
      });
      if (response.data.success) {
        return response.data.data ?? { message: 'Registration successful' };
      }
      throw new Error(response.data.error?.message || 'Registration failed');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return {
          message:
            'Registration successful (mock). Verify skipped in fallback mode — you can sign in with demo credentials.',
        };
      }
      throw error;
    }
  },

  /**
   * Logout user and purge tokens
   */
  async logout(): Promise<void> {
    try {
      const refreshToken = localStorage.getItem('eviq-refresh-token');
      if (refreshToken) {
        await apiClient.post('/auth/logout', { refreshToken });
      }
    } catch {
      // Ignore network errors on logout
    } finally {
      localStorage.removeItem('eviq-jwt-token');
      localStorage.removeItem('eviq-refresh-token');
      localStorage.removeItem('eviq-user-profile');
      localStorage.setItem('eviq-auth', 'logged_out');
    }
  },

  /**
   * Send forgot password request
   */
  async forgotPassword(email: string): Promise<boolean> {
    try {
      const res = await apiClient.post<ApiResponse>('/auth/forgot-password', { email });
      return !!res.data.success;
    } catch (error) {
      if (IS_MOCK_FALLBACK) return true;
      throw error;
    }
  },

  /**
   * Verify email OTP / token (frontend sends `{ code }`)
   */
  async verifyEmailOtp(code: string): Promise<boolean> {
    try {
      const res = await apiClient.post<ApiResponse>('/auth/verify-email', { code, token: code });
      return !!res.data.success;
    } catch (error) {
      if (IS_MOCK_FALLBACK) return true;
      throw error;
    }
  },

  async resetPassword(token: string, newPassword: string): Promise<boolean> {
    try {
      const res = await apiClient.post<ApiResponse>('/auth/reset-password', { token, newPassword });
      return !!res.data.success;
    } catch (error) {
      if (IS_MOCK_FALLBACK) return true;
      throw error;
    }
  },
};

export default authService;
