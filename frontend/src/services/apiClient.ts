import axios, { AxiosInstance, AxiosError, InternalAxiosRequestConfig } from 'axios';

// Base API URL configured via environment or defaulting to local Modular Monolith port
export const API_BASE_URL = import.meta.env.VITE_API_BASE_URL || 'http://localhost:5000/api/v1';
export const IS_MOCK_FALLBACK =
  import.meta.env.VITE_ENABLE_MOCK_FALLBACK === 'true' || import.meta.env.MODE === 'test';

// Standard Unified API Response Envelope matching docs/ARCHITECTURE.md
export interface ApiResponse<T = unknown> {
  success: boolean;
  data?: T;
  meta?: {
    page?: number;
    limit?: number;
    total?: number;
    [key: string]: unknown;
  };
  error?: {
    code: string;
    message: string;
    details?: unknown;
  };
}

// Global Axios Instance
export const apiClient: AxiosInstance = axios.create({
  baseURL: API_BASE_URL,
  timeout: 15000,
  headers: {
    'Content-Type': 'application/json',
    Accept: 'application/json',
  },
});

export const SESSION_EXPIRED_EVENT = 'eviq:session-expired';

export function getAccessToken(): string | null {
  try {
    if (localStorage.getItem('eviq-auth') === 'logged_out') return null;
    const token = localStorage.getItem('eviq-jwt-token');
    return token && token.trim() ? token.trim() : null;
  } catch {
    return null;
  }
}

function clearSessionStorage(): void {
  localStorage.removeItem('eviq-jwt-token');
  localStorage.removeItem('eviq-refresh-token');
  localStorage.removeItem('eviq-user-profile');
  localStorage.setItem('eviq-auth', 'logged_out');
}

// Request Interceptor: Attach JWT whenever a token is stored (unless explicitly logged out)
apiClient.interceptors.request.use(
  (config: InternalAxiosRequestConfig) => {
    const token = getAccessToken();
    if (token) {
      config.headers.Authorization = `Bearer ${token}`;
    }
    return config;
  },
  (error: AxiosError) => {
    return Promise.reject(error);
  }
);

const AUTH_PATHS_WITHOUT_SESSION_CLEAR = [
  '/auth/login',
  '/auth/register',
  '/auth/refresh',
  '/auth/logout',
  '/auth/forgot-password',
  '/auth/reset-password',
  '/auth/verify-email',
];

function requestPath(url?: string): string {
  return url || '';
}

function isAuthHandshake(url?: string): boolean {
  const path = requestPath(url);
  return AUTH_PATHS_WITHOUT_SESSION_CLEAR.some((item) => path.includes(item));
}

let refreshInFlight: Promise<string | null> | null = null;

async function refreshAccessToken(): Promise<string | null> {
  const refreshToken = localStorage.getItem('eviq-refresh-token');
  if (!refreshToken) return null;
  const response = await axios.post<ApiResponse<{ token?: string; accessToken?: string; refreshToken?: string }>>(
    `${API_BASE_URL}/auth/refresh`,
    { refreshToken },
    { headers: { 'Content-Type': 'application/json', Accept: 'application/json' } }
  );
  const data = response.data.data;
  const nextAccess = data?.token || data?.accessToken;
  if (!response.data.success || !nextAccess) return null;
  localStorage.setItem('eviq-jwt-token', nextAccess);
  if (data.refreshToken) localStorage.setItem('eviq-refresh-token', data.refreshToken);
  return nextAccess;
}

// Response Interceptor: Centralized error handling
apiClient.interceptors.response.use(
  (response) => {
    return response;
  },
  async (error: AxiosError<ApiResponse>) => {
    // If backend returns a structured error envelope
    if (error.response?.data?.error) {
      console.warn(`[API Error ${error.response.status}]:`, error.response.data.error.message);
    }

    const original = error.config as (InternalAxiosRequestConfig & { _retried?: boolean }) | undefined;
    const status = error.response?.status;

    if (status === 401 && original && !original._retried && !isAuthHandshake(original.url)) {
      original._retried = true;
      try {
        if (!refreshInFlight) {
          refreshInFlight = refreshAccessToken().finally(() => {
            refreshInFlight = null;
          });
        }
        const nextAccess = await refreshInFlight;
        if (nextAccess) {
          original.headers.Authorization = `Bearer ${nextAccess}`;
          return apiClient(original);
        }
      } catch {
        // Refresh failed; fall through to session clear.
      }
      try {
        clearSessionStorage();
        window.dispatchEvent(new CustomEvent(SESSION_EXPIRED_EVENT));
      } catch {
        // Ignore
      }
    }

    return Promise.reject(error);
  }
);

export default apiClient;
