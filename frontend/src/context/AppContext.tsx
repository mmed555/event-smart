import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import {
  EventItem,
  Role,
  Booking,
  DigitalTicket,
  NotificationItem,
  UserProfile,
  AdminTab,
  AdminUserItem,
  VendorKYCItem,
  AdminModerationEvent,
  AdminCategoryItem,
  AdminDisputeItem,
  AdminBroadcastItem,
  AdminSystemHealthMetrics,
  AdminLiveOverview,
  EMPTY_ADMIN_LIVE_OVERVIEW,
  AdminSystemSettings,
  VendorTab,
  VendorCompanyProfile,
  VendorServiceItem,
  VendorRFQItem,
  VendorQuotationItem,
  VendorServiceOrderItem,
  VendorReviewItem,
  VendorPayoutSettings,
  ServiceOrderStatus,
  KYCStatus,
  OrganizerTab,
  OrganizerProfile,
  GateScanRecord,
  OrganizerRFQPayload,
  OrganizerQuotationComparison,
  OrganizerServiceOrder,
  TicketTier,
  Speaker,
  AgendaItem,
  Sponsor,
} from '../types';
import { INITIAL_EVENTS, DEFAULT_ATTENDEE_USER } from '../mock/data';
import {
  eventsService,
  getEventsApiErrorMessage,
  agendaItemToSchedulePayload,
} from '../services/eventsService';
import { aiService } from '../services/aiService';
import { adminService, getAdminApiErrorMessage } from '../services/adminService';
import { vendorService, getVendorApiErrorMessage } from '../services/vendorService';
import {
  organizerMarketplaceService,
  getOrganizerMarketplaceErrorMessage,
  type OrganizerMarketplaceVendor,
} from '../services/organizerMarketplaceService';
import { authService } from '../services/authService';
import { ticketsService, getTicketsApiErrorMessage } from '../services/ticketsService';
import { accountService, getAccountApiErrorMessage } from '../services/accountService';
import {
  organizerOpsService,
  type OrganizerBookingRow,
} from '../services/organizerOpsService';
import { getVendorDashboard } from '../services/vendorDashboard';
import { joinGateRoom, leaveGateRoom, onAttendanceUpdate } from '../services/socketService';
import { getAccessToken, IS_MOCK_FALLBACK, SESSION_EXPIRED_EVENT } from '../services/apiClient';
import {
  INITIAL_ADMIN_USERS,
  INITIAL_VENDOR_KYC,
  INITIAL_MODERATION_EVENTS,
  INITIAL_ADMIN_CATEGORIES,
  INITIAL_ADMIN_DISPUTES,
  INITIAL_ADMIN_BROADCASTS,
  INITIAL_ADMIN_SYSTEM_METRICS,
  INITIAL_ADMIN_SETTINGS,
} from '../mock/adminData';
import {
  INITIAL_VENDOR_PROFILE,
  INITIAL_VENDOR_SERVICES,
  INITIAL_VENDOR_RFQS,
  INITIAL_VENDOR_QUOTATIONS,
  INITIAL_VENDOR_ORDERS,
  INITIAL_VENDOR_REVIEWS,
  INITIAL_VENDOR_PAYOUT_SETTINGS,
} from '../mock/vendorData';
import {
  DEFAULT_ORGANIZER_PROFILE,
  INITIAL_GATE_SCANS,
  INITIAL_ORGANIZER_RFQS,
  INITIAL_QUOTATIONS_COMPARISON,
  INITIAL_ORGANIZER_ORDERS,
} from '../mock/organizerData';

export type ScreenId =
  | 'system'
  | 'landing'
  | 'auth'
  | 'ai'
  | 'search'
  | 'details'
  | 'tickets'
  | 'speaker'
  | 'profile'
  | 'org'
  | 'wizard'
  | 'planner'
  | 'checkin'
  | 'market'
  | 'quotes'
  | 'vendor'
  | 'admin'
  | 'mobile'
  | 'forgot-password'
  | 'reset-password'
  | 'verify-email'
  | 'help'
  | 'terms'
  | 'privacy'
  | 'forbidden'
  | 'server-error'
  | 'not-found';

export interface MultiTicketSelectionItem {
  tierId: string;
  quantity: number;
}

export interface AttendeeInputItem {
  name: string;
  email?: string;
  tierId: string;
}

export interface ScreenParams {
  id?: number;
  speakerId?: string;
  eventId?: number;
  q?: string;
  city?: string;
  date?: string;
  cat?: string;
  role?: Role;
  [key: string]: unknown;
}

export interface ToastState {
  message: string;
  tone: 'ok' | 'err' | 'info';
}

interface AppContextType {
  screen: ScreenId;
  screenParams: ScreenParams;
  role: Role;
  currentUser: UserProfile | null;
  isAuthenticated: boolean;
  events: EventItem[];
  favs: number[];
  bookings: Booking[];
  tickets: DigitalTicket[];
  notifications: NotificationItem[];
  toast: ToastState | null;
  dismissToast: () => void;
  isLoading: boolean;
  setIsLoading: (loading: boolean) => void;
  toggleLoading: () => void;
  go: (screen: ScreenId, params?: ScreenParams) => void;
  setRole: (role: Role) => void;
  setCurrentUser: (user: UserProfile | null) => void;
  updateUserProfile: (updates: Partial<UserProfile>) => Promise<void>;
  changePassword: (currentPassword: string, newPassword: string) => Promise<void>;
  cancelBooking: (bookingId: string) => Promise<void>;
  loadTicketQr: (ticketId: string) => Promise<void>;
  organizerBookings: OrganizerBookingRow[];
  exportOrganizerBookings: () => Promise<void>;
  eventCategories: Array<{ id: number; name: string; nameAr: string; slug: string }>;
  vendorDashboard: {
    winRate: number;
    completedRevenue: number;
    completedOrders: number;
    reviewsCount: number;
  } | null;
  /** Apply a live (or mock) auth session from authService. */
  login: (user: UserProfile) => void;
  logout: () => void;
  toggleFav: (eventId: number) => void;
  bookTickets: (
    eventId: number,
    tierId: string,
    quantity: number,
    attendeeName: string,
    attendeeEmail: string
  ) => Promise<boolean>;
  bookMultiTickets: (
    eventId: number,
    items: MultiTicketSelectionItem[],
    buyerName: string,
    buyerEmail: string,
    attendees?: AttendeeInputItem[]
  ) => Promise<{ success: boolean; bookingId: string }>;
  payBooking: (bookingId: string) => void;
  showToast: (message: string, tone?: 'ok' | 'err' | 'info') => void;
  markAllNotificationsRead: () => void;
  resetDemoData: () => void;

  // Super Admin Domain State & Actions
  activeAdminTab: AdminTab;
  setActiveAdminTab: (tab: AdminTab, params?: Record<string, unknown>) => void;
  selectedAdminUserId: string | null;
  setSelectedAdminUserId: (id: string | null) => void;
  selectedAdminKycId: string | null;
  setSelectedAdminKycId: (id: string | null) => void;
  selectedAdminEventId: number | null;
  setSelectedAdminEventId: (id: number | null) => void;
  adminUsers: AdminUserItem[];
  adminKycQueue: VendorKYCItem[];
  adminEventsQueue: AdminModerationEvent[];
  adminCategories: AdminCategoryItem[];
  adminDisputes: AdminDisputeItem[];
  adminBroadcasts: AdminBroadcastItem[];
  adminMetrics: AdminSystemHealthMetrics;
  adminOverview: AdminLiveOverview;
  refreshAdminHealth: () => Promise<void>;
  adminSettings: AdminSystemSettings;
  addAdminUser: (
    userData: Omit<AdminUserItem, 'id' | 'joinedDate'> & { id?: string; password: string }
  ) => void;
  refreshAdminUsers: () => Promise<void>;
  toggleUserStatus: (userId: string, reason?: string) => void;
  reviewKyc: (kycId: string, status: 'VERIFIED' | 'REJECTED' | 'REVISION_REQUESTED', notes?: string) => void;
  moderateEvent: (eventId: number, status: 'Approved' | 'Rejected' | 'Cancelled', notes?: string) => void;
  addCategory: (cat: Omit<AdminCategoryItem, 'id'>) => void;
  toggleCategoryActive: (id: string) => void;
  updateDisputeStatus: (id: string, status: 'Open' | 'In Progress' | 'Resolved', note?: string) => void;
  sendBroadcast: (broadcast: Omit<AdminBroadcastItem, 'id' | 'sentAt'>) => void;
  updateAdminSettings: (settings: Partial<AdminSystemSettings>) => void;

  // Vendor & Execution Company Domain State & Actions (V01 - V16)
  activeVendorTab: VendorTab;
  setActiveVendorTab: (tab: VendorTab, params?: Record<string, unknown>) => void;
  vendorProfile: VendorCompanyProfile;
  updateVendorProfile: (updates: Partial<VendorCompanyProfile>) => void;
  vendorServices: VendorServiceItem[];
  addVendorService: (service: Omit<VendorServiceItem, 'id'>) => void;
  updateVendorService: (id: string, updates: Partial<VendorServiceItem>) => void;
  deleteVendorService: (id: string) => void;
  toggleVendorServiceActive: (id: string) => void;
  vendorRfqs: VendorRFQItem[];
  selectedVendorRfqId: string | null;
  setSelectedVendorRfqId: (id: string | null) => void;
  vendorQuotations: VendorQuotationItem[];
  selectedQuotationId: string | null;
  setSelectedQuotationId: (id: string | null) => void;
  submitQuotation: (quotation: Omit<VendorQuotationItem, 'id' | 'submittedAt' | 'status'>) => void;
  withdrawQuotation: (id: string) => void;
  vendorOrders: VendorServiceOrderItem[];
  selectedVendorOrderId: string | null;
  setSelectedVendorOrderId: (id: string | null) => void;
  updateServiceOrderStatus: (orderId: string, status: ServiceOrderStatus) => void;
  toggleOrderMilestone: (orderId: string, milestoneId: string) => void;
  addOrderNote: (orderId: string, text: string) => void;
  vendorReviews: VendorReviewItem[];
  replyToVendorReview: (reviewId: string, replyText: string) => void;
  vendorPayoutSettings: VendorPayoutSettings;
  updateVendorPayoutSettings: (settings: Partial<VendorPayoutSettings>) => void;
  setVendorKycStatus: (status: KYCStatus) => void;
  submitVendorKyc: (commercialRegister: File, taxCard: File) => Promise<void>;
  openVendorKycDocument: (type: 'commercial-register' | 'tax-card') => Promise<void>;

  // Organizer Domain State & Actions (O01 - O25)
  activeOrganizerTab: OrganizerTab;
  setActiveOrganizerTab: (tab: OrganizerTab, params?: Record<string, unknown>) => void;
  organizerProfile: OrganizerProfile;
  updateOrganizerProfile: (updates: Partial<OrganizerProfile>) => void;
  gateScans: GateScanRecord[];
  gateOpen: boolean;
  toggleGate: () => void;
  verifyGateTicket: (
    code: string
  ) => Promise<{ status: 'ADMIT' | 'DUPLICATE' | 'INVALID'; reason?: string; ticket?: DigitalTicket }>;
  organizerRfqs: OrganizerRFQPayload[];
  createOrganizerRFQ: (rfqData: Omit<OrganizerRFQPayload, 'id' | 'rfqCode' | 'createdAt' | 'quotationsReceivedCount' | 'status'>) => Promise<boolean>;
  organizerQuotes: Record<string, OrganizerQuotationComparison[]>;
  awardQuotationContract: (rfqId: string, quoteId: string) => Promise<boolean>;
  organizerOrders: OrganizerServiceOrder[];
  organizerMarketplaceVendors: OrganizerMarketplaceVendor[];
  toggleOrganizerOrderMilestone: (orderId: string, milestoneId: string) => void;
  confirmOrderDeliverables: (orderId: string) => void;
  submitOrganizerVendorReview: (orderId: string, vendorId: string, rating: number, review: string) => void;
  selectedCommandCenterEventId: number;
  setSelectedCommandCenterEventId: (id: number) => void;
  organizerEvents: EventItem[];
  refreshOrganizerEvents: (focusEventId?: number) => Promise<void>;
  publishOrganizerEvent: (eventId: number) => Promise<void>;
  submitEventForApproval: (
    eventData: Partial<EventItem> & Record<string, unknown>
  ) => Promise<number | null>;
  updateEventTiers: (eventId: number, tiers: TicketTier[]) => void;
  updateEventAgenda: (eventId: number, agenda: AgendaItem[]) => void;
  updateEventSpeakers: (eventId: number, speakers: Speaker[]) => void;
  updateEventSponsors: (eventId: number, sponsors: Sponsor[]) => void;
}

export const screenToPath = (s: ScreenId, params: ScreenParams = {}): string => {
  switch (s) {
    case 'landing':
      return '/';
    case 'auth':
      return '/auth';
    case 'ai':
      return '/ai';
    case 'search':
      return params.cat
        ? `/search?cat=${encodeURIComponent(String(params.cat))}`
        : params.q
        ? `/search?q=${encodeURIComponent(String(params.q))}`
        : '/search';
    case 'details':
      return params.id ? `/events/${params.id}` : '/details';
    case 'speaker':
      return params.speakerId ? `/speaker/${params.speakerId}` : '/speaker';
    case 'tickets':
      return '/tickets';
    case 'profile':
      return '/profile';
    case 'system':
      return '/design-system';
    case 'admin':
      return '/admin/overview';
    case 'org':
    case 'wizard':
    case 'planner':
    case 'checkin':
    case 'market':
    case 'quotes':
      if (params.orgTab) return `/organizer/${params.orgTab}`;
      if (s === 'wizard') return '/organizer/wizard';
      if (s === 'planner') return '/organizer/ai-planner';
      if (s === 'checkin') return '/organizer/checkin';
      if (s === 'market') return '/organizer/marketplace';
      if (s === 'quotes') return '/organizer/quotes';
      return '/organizer/overview';
    case 'vendor':
      return params.vendorTab ? `/vendor/${params.vendorTab}` : '/vendor/overview';
    case 'mobile':
      return '/mobile';
    case 'forgot-password':
      return '/forgot-password';
    case 'reset-password':
      return '/reset-password';
    case 'verify-email':
      return params.email
        ? `/verify-email?email=${encodeURIComponent(String(params.email))}`
        : '/verify-email';
    case 'help':
      return '/help';
    case 'terms':
      return '/terms';
    case 'privacy':
      return '/privacy';
    case 'forbidden':
      return '/forbidden';
    case 'server-error':
      return '/server-error';
    case 'not-found':
      return '/404';
    default:
      return '/';
  }
};

export const pathToScreen = (
  pathname: string,
  search: string = ''
): { screen: ScreenId; params?: ScreenParams; adminTab?: AdminTab; vendorTab?: VendorTab; orgTab?: OrganizerTab } => {
  if (pathname.startsWith('/admin')) {
    const parts = pathname.split('/').filter(Boolean);
    const tab = (parts[1] as AdminTab) || 'overview';
    return { screen: 'admin', adminTab: tab };
  }
  if (pathname.startsWith('/vendor')) {
    const parts = pathname.split('/').filter(Boolean);
    const tab = (parts[1] as VendorTab) || 'overview';
    return { screen: 'vendor', vendorTab: tab };
  }
  if (pathname.startsWith('/organizer') || pathname === '/org') {
    const parts = pathname.split('/').filter(Boolean);
    const tab = (parts[1] as OrganizerTab) || 'overview';
    return { screen: 'org', orgTab: tab };
  }
  if (pathname === '/auth') return { screen: 'auth' };
  if (pathname === '/ai') return { screen: 'ai' };
  if (pathname.startsWith('/search')) {
    const searchParams = new URLSearchParams(search);
    const q = searchParams.get('q') || undefined;
    const cat = searchParams.get('cat') || undefined;
    return { screen: 'search', params: { q, cat } };
  }
  if (pathname.startsWith('/events/')) {
    const id = Number(pathname.split('/')[2]);
    return { screen: 'details', params: { id: isNaN(id) ? 1 : id } };
  }
  if (pathname === '/details') return { screen: 'details', params: { id: 1 } };
  if (pathname.startsWith('/speaker')) {
    const parts = pathname.split('/').filter(Boolean);
    const speakerId = parts[1] || undefined;
    return { screen: 'speaker', params: { speakerId } };
  }
  if (pathname === '/tickets') return { screen: 'tickets' };
  if (pathname === '/profile') return { screen: 'profile' };
  if (pathname === '/design-system') return { screen: 'system' };
  if (pathname === '/forgot-password') return { screen: 'forgot-password' };
  if (pathname === '/reset-password') return { screen: 'reset-password' };
  if (pathname === '/verify-email') return { screen: 'verify-email' };
  if (pathname === '/help') return { screen: 'help' };
  if (pathname === '/terms') return { screen: 'terms' };
  if (pathname === '/privacy') return { screen: 'privacy' };
  if (pathname === '/forbidden') return { screen: 'forbidden' };
  if (pathname === '/server-error') return { screen: 'server-error' };
  if (pathname === '/404') return { screen: 'not-found' };
  if (pathname.startsWith('/organizer') || pathname === '/org') return { screen: 'org' };
  if (pathname.startsWith('/vendor')) return { screen: 'vendor' };
  if (pathname.startsWith('/mobile')) return { screen: 'mobile' };
  return { screen: 'landing' };
};

const AppContext = createContext<AppContextType | null>(null);

export const AppProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const navigate = useNavigate();
  const location = useLocation();

  const initialInfo = pathToScreen(location.pathname, location.search);

  const [screen, setScreen] = useState<ScreenId>(initialInfo.screen);
  const [screenParams, setScreenParams] = useState<ScreenParams>(initialInfo.params || {});
  const [role, setRoleState] = useState<Role>(() => {
    if (initialInfo.screen === 'admin') return 'admin';
    if (initialInfo.screen === 'org') return 'organizer';
    if (initialInfo.screen === 'vendor') return 'vendor';
    return 'attendee';
  });

  // Authenticated user: restore from storage when JWT (or mock fallback) is present.
  const [currentUser, setCurrentUser] = useState<UserProfile | null>(() => {
    const authStatus = localStorage.getItem('eviq-auth');
    if (authStatus === 'logged_out') return null;
    const token = localStorage.getItem('eviq-jwt-token');
    const saved = localStorage.getItem('eviq-user-profile');
    if (saved && (token || IS_MOCK_FALLBACK)) {
      try {
        return JSON.parse(saved) as UserProfile;
      } catch {
        return IS_MOCK_FALLBACK ? DEFAULT_ATTENDEE_USER : null;
      }
    }
    return IS_MOCK_FALLBACK ? DEFAULT_ATTENDEE_USER : null;
  });

  // Live mode requires a JWT; PrototypeBar role alone is not a session.
  const isAuthenticated =
    currentUser !== null && (IS_MOCK_FALLBACK || Boolean(getAccessToken()));

  useEffect(() => {
    const onSessionExpired = () => {
      setCurrentUser(null);
      setRoleState('attendee');
    };
    window.addEventListener(SESSION_EXPIRED_EVENT, onSessionExpired);
    return () => window.removeEventListener(SESSION_EXPIRED_EVENT, onSessionExpired);
  }, []);

  const updateUserProfile = async (updates: Partial<UserProfile>) => {
    if (!currentUser) return;
    if (IS_MOCK_FALLBACK) {
      const updated = { ...currentUser, ...updates };
      setCurrentUser(updated);
      localStorage.setItem('eviq-user-profile', JSON.stringify(updated));
      return;
    }
    try {
      const saved = await accountService.updateMe(updates, currentUser);
      const merged = { ...saved, avatar: updates.avatar ?? saved.avatar };
      setCurrentUser(merged);
      localStorage.setItem('eviq-user-profile', JSON.stringify(merged));
    } catch (error) {
      showToast(getAccountApiErrorMessage(error, 'Failed to save profile'), 'err');
      throw error;
    }
  };

  const changePassword = async (currentPassword: string, newPassword: string) => {
    if (IS_MOCK_FALLBACK) return;
    await accountService.changePassword(currentPassword, newPassword);
  };

  const login = (user: UserProfile) => {
    localStorage.removeItem('eviq-auth');
    setRoleState(user.role);
    setCurrentUser(user);
    localStorage.setItem('eviq-user-profile', JSON.stringify(user));
  };

  const logout = () => {
    void authService.logout().finally(() => {
      setCurrentUser(null);
      setRoleState('attendee');
      showToast('تم تسجيل الخروج بنجاح', 'info');
      go('landing');
    });
  };

  const [events, setEvents] = useState<EventItem[]>([]);
  const [favs, setFavs] = useState<number[]>([]);
  const [notifications, setNotifications] = useState<NotificationItem[]>([]);
  const [eventCategories, setEventCategories] = useState<
    Array<{ id: number; name: string; nameAr: string; slug: string }>
  >([]);
  const [organizerBookings, setOrganizerBookings] = useState<OrganizerBookingRow[]>([]);
  const [vendorDashboard, setVendorDashboard] = useState<{
    winRate: number;
    completedRevenue: number;
    completedOrders: number;
    reviewsCount: number;
  } | null>(null);
  const [toast, setToast] = useState<ToastState | null>(null);
  const [isLoading, setIsLoading] = useState<boolean>(false);

  const toggleLoading = () => {
    setIsLoading((prev) => !prev);
  };

  // Live mode starts empty; mock fallback fills via ticketsService when offline.
  const [bookings, setBookings] = useState<Booking[]>([]);
  const [tickets, setTickets] = useState<DigitalTicket[]>([]);

  const go = (newScreen: ScreenId, params: ScreenParams = {}) => {
    setScreenParams(params);
    setScreen(newScreen);
    sessionStorage.setItem('eviq-screen', newScreen);
    const targetPath = screenToPath(newScreen, params);
    if (location.pathname + location.search !== targetPath) {
      navigate(targetPath);
    }
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const setRole = (newRole: Role) => {
    setRoleState(newRole);
    if (newRole === 'attendee') {
      go('landing');
    } else if (newRole === 'organizer') {
      go('org');
    } else if (newRole === 'vendor') {
      go('vendor');
    } else if (newRole === 'admin') {
      go('admin');
    }
  };

  const showToast = (message: string, tone: 'ok' | 'err' | 'info' = 'ok') => {
    setToast({ message, tone });
  };
  const dismissToast = () => setToast(null);

  useEffect(() => {
    if (toast) {
      const timer = setTimeout(() => setToast(null), 3500);
      return () => clearTimeout(timer);
    }
  }, [toast]);

  // Live discovery: load events from backend (empty until published rows exist).
  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const remote = await eventsService.getEvents({ limit: 50 });
        if (!cancelled) setEvents(remote);
      } catch {
        if (!cancelled && IS_MOCK_FALLBACK) {
          setEvents(INITIAL_EVENTS);
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const categories = await accountService.listCategories();
        if (!cancelled) setEventCategories(categories);
      } catch {
        if (!cancelled) setEventCategories([]);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  useEffect(() => {
    if (!currentUser || !getAccessToken() || IS_MOCK_FALLBACK) {
      if (!currentUser) {
        setFavs([]);
        setNotifications([]);
        setBookings([]);
        setTickets([]);
      }
      return;
    }
    let cancelled = false;
    (async () => {
      try {
        const profile = await accountService.getMe(currentUser);
        if (!cancelled) {
          setCurrentUser(profile);
          localStorage.setItem('eviq-user-profile', JSON.stringify(profile));
        }
      } catch {
        // Keep the session profile if /users/me is unavailable.
      }
      if (currentUser.role === 'attendee') {
        try {
          const ids = await accountService.listFavoriteIds();
          if (!cancelled) setFavs(ids);
        } catch {
          if (!cancelled) setFavs([]);
        }
        try {
          const wallet = await ticketsService.listMyWallet({
            name: currentUser.name,
            email: currentUser.email,
          });
          if (!cancelled) {
            setBookings(wallet.bookings);
            setTickets(wallet.tickets);
          }
        } catch {
          if (!cancelled) {
            setBookings([]);
            setTickets([]);
          }
        }
        try {
          const recommended = await aiService.getRecommendations();
          if (!cancelled && recommended.length > 0) {
            setEvents((prev) =>
              prev.map((event) => {
                const match = recommended.find((item) => item.id === event.id);
                return match ? { ...event, match: match.score } : event;
              })
            );
          }
        } catch {
          // Recommendations stay unset when the advisory endpoint is unavailable.
        }
      }
      try {
        const notes = await accountService.listNotifications(currentUser.role);
        if (!cancelled) setNotifications(notes);
      } catch {
        if (!cancelled) setNotifications([]);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [currentUser?.id, currentUser?.role]);

  const cancelBooking = async (bookingId: string) => {
    try {
      await ticketsService.cancelBooking(bookingId);
      setBookings((prev) => prev.map((booking) => (booking.id === bookingId ? { ...booking, status: 'Cancelled' } : booking)));
      setTickets((prev) =>
        prev.map((ticket) => (ticket.bookingId === bookingId ? { ...ticket, status: 'Cancelled' } : ticket))
      );
      showToast('تم إلغاء الحجز', 'ok');
    } catch (error) {
      showToast(getTicketsApiErrorMessage(error, 'Failed to cancel booking'), 'err');
    }
  };

  const loadTicketQr = async (ticketId: string) => {
    try {
      const qr = await ticketsService.getTicketQr(ticketId);
      setTickets((prev) =>
        prev.map((ticket) =>
          ticket.id === ticketId
            ? { ...ticket, qrToken: qr.token, qrImageDataUrl: qr.qrImageDataUrl, ticketCode: qr.ticketCode }
            : ticket
        )
      );
    } catch {
      // Modal still shows the stored ticket code if QR fetch fails.
    }
  };

  const exportOrganizerBookings = async () => {
    try {
      const chunks: string[] = [];
      for (const event of organizerEvents) {
        const csv = await organizerOpsService.exportEventBookingsCsv(event.id);
        if (csv) chunks.push(csv);
      }
      const blob = new Blob([chunks.join('\n')], { type: 'text/csv;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = 'organizer-bookings.csv';
      link.click();
      URL.revokeObjectURL(url);
    } catch (error) {
      showToast(getEventsApiErrorMessage(error, 'Failed to export bookings'), 'err');
    }
  };

  const toggleFav = (eventId: number) => {
    const exists = favs.includes(eventId);
    if (!IS_MOCK_FALLBACK) {
      if (!getAccessToken()) {
        showToast('يلزم تسجيل الدخول لحفظ المفضلة', 'err');
        go('auth');
        return;
      }
      void (async () => {
        try {
          if (exists) {
            await accountService.removeFavorite(eventId);
            setFavs((prev) => prev.filter((id) => id !== eventId));
            showToast('Event removed from saved favorites', 'info');
          } else {
            await accountService.addFavorite(eventId);
            setFavs((prev) => (prev.includes(eventId) ? prev : [...prev, eventId]));
            showToast('Event saved to favorites', 'ok');
          }
        } catch (error) {
          showToast(getAccountApiErrorMessage(error, 'Failed to update favorites'), 'err');
        }
      })();
      return;
    }
    setFavs((prev) => {
      if (exists) {
        showToast('Event removed from saved favorites', 'info');
        return prev.filter((id) => id !== eventId);
      }
      showToast('Event saved to favorites', 'ok');
      return [...prev, eventId];
    });
  };

  const applyBookingBundle = (
    eventId: number,
    tierUpdates: Array<{ tierId: string; quantity: number }>,
    bundle: { booking: Booking; tickets: DigitalTicket[] },
    toastMessage: string
  ) => {
    const totalQty = tierUpdates.reduce((sum, t) => sum + t.quantity, 0);
    setEvents((prev) =>
      prev.map((ev) => {
        if (ev.id !== eventId) return ev;
        return {
          ...ev,
          left: Math.max(0, ev.left - totalQty),
          tiers: ev.tiers?.map((t) => {
            const match = tierUpdates.find((u) => u.tierId === t.id);
            if (!match) return t;
            return { ...t, remaining: Math.max(0, t.remaining - match.quantity) };
          }),
        };
      })
    );
    setBookings((prev) => [bundle.booking, ...prev]);
    setTickets((prev) => [...bundle.tickets, ...prev]);
    setNotifications((prev) => [
      {
        id: `n-${Date.now()}`,
        role: 'attendee',
        title: 'Booking Confirmed',
        body: toastMessage,
        read: false,
        timestamp: 'Just now',
        link: { screen: 'tickets' },
      },
      ...prev,
    ]);
    showToast(toastMessage, 'ok');
  };

  const requireLiveSession = (): boolean => {
    if (IS_MOCK_FALLBACK || getAccessToken()) return true;
    showToast(
      'يلزم تسجيل الدخول لحجز التذاكر. استخدم شاشة Auth أو أزرار التجربة السريعة.',
      'err'
    );
    go('auth');
    return false;
  };

  const bookTickets = async (
    eventId: number,
    tierId: string,
    quantity: number,
    attendeeName: string,
    attendeeEmail: string
  ): Promise<boolean> => {
    const targetEvent = events.find((e) => e.id === eventId);
    if (!targetEvent) return false;
    if (!requireLiveSession()) return false;

    try {
      const bundle = await ticketsService.createBooking({
        eventId,
        tierId,
        quantity,
        attendees: [{ name: attendeeName, email: attendeeEmail }],
      });
      applyBookingBundle(
        eventId,
        [{ tierId, quantity }],
        bundle,
        `Booking successful! Your QR ticket for ${targetEvent.title} is ready.`
      );
      return true;
    } catch (error) {
      showToast(getTicketsApiErrorMessage(error, 'Booking failed'), 'err');
      return false;
    }
  };

  const bookMultiTickets = async (
    eventId: number,
    items: MultiTicketSelectionItem[],
    buyerName: string,
    buyerEmail: string,
    attendees?: AttendeeInputItem[]
  ): Promise<{ success: boolean; bookingId: string }> => {
    const targetEvent = events.find((e) => e.id === eventId);
    if (!targetEvent) return { success: false, bookingId: '' };

    const activeItems = items.filter((it) => it.quantity > 0);
    if (activeItems.length === 0) return { success: false, bookingId: '' };
    if (!requireLiveSession()) return { success: false, bookingId: '' };

    try {
      const attendeePayload =
        attendees && attendees.length > 0
          ? attendees.map((a) => ({ name: a.name || buyerName, email: buyerEmail }))
          : [{ name: buyerName, email: buyerEmail }];

      const bundle = await ticketsService.createBookingWithItems({
        eventId,
        items: activeItems.map((it) => ({
          ticketTypeId: Number(it.tierId),
          quantity: it.quantity,
        })),
        confirmImmediately: true,
        attendees: attendeePayload,
      });

      const totalQty = activeItems.reduce((sum, it) => sum + it.quantity, 0);
      applyBookingBundle(
        eventId,
        activeItems.map((it) => ({ tierId: it.tierId, quantity: it.quantity })),
        bundle,
        `Confirmed ${totalQty} ticket(s) for ${targetEvent.title}. Check your tickets wallet.`
      );
      return { success: true, bookingId: bundle.booking.id };
    } catch (error) {
      showToast(getTicketsApiErrorMessage(error, 'Booking failed'), 'err');
      return { success: false, bookingId: '' };
    }
  };

  const payBooking = (bookingId: string) => {
    void (async () => {
      try {
        await ticketsService.payBooking(bookingId);
        setBookings((prev) =>
          prev.map((b) => (b.id === bookingId ? { ...b, status: 'Confirmed' } : b))
        );
        setTickets((prev) =>
          prev.map((tk) =>
            tk.bookingId === bookingId ? { ...tk, status: 'Confirmed' } : tk
          )
        );
        showToast('Payment confirmed! QR tickets activated.', 'ok');
      } catch (error) {
        showToast(getTicketsApiErrorMessage(error, 'Payment failed'), 'err');
      }
    })();
  };

  // Super Admin Domain States
  const [activeAdminTab, setActiveAdminTabState] = useState<AdminTab>(initialInfo.adminTab || 'overview');
  const [selectedAdminUserId, setSelectedAdminUserId] = useState<string | null>(null);
  const [selectedAdminKycId, setSelectedAdminKycId] = useState<string | null>(null);
  const [selectedAdminEventId, setSelectedAdminEventId] = useState<number | null>(null);

  // Vendor & Execution Company Domain States (V01 - V16)
  const [activeVendorTab, setActiveVendorTabState] = useState<VendorTab>(initialInfo.vendorTab || 'overview');
  const [vendorProfile, setVendorProfile] = useState<VendorCompanyProfile>(
    IS_MOCK_FALLBACK
      ? INITIAL_VENDOR_PROFILE
      : {
          ...INITIAL_VENDOR_PROFILE,
          kycStatus: 'UNVERIFIED',
          name: '',
          nameAr: '',
          gallery: [],
          crNumber: '—',
          taxNumber: '—',
        }
  );
  const [vendorServices, setVendorServices] = useState<VendorServiceItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_VENDOR_SERVICES : []
  );
  const [vendorRfqs, setVendorRfqs] = useState<VendorRFQItem[]>(IS_MOCK_FALLBACK ? INITIAL_VENDOR_RFQS : []);
  const [selectedVendorRfqId, setSelectedVendorRfqId] = useState<string | null>(null);
  const [vendorQuotations, setVendorQuotations] = useState<VendorQuotationItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_VENDOR_QUOTATIONS : []
  );
  const [selectedQuotationId, setSelectedQuotationId] = useState<string | null>(null);
  const [vendorOrders, setVendorOrders] = useState<VendorServiceOrderItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_VENDOR_ORDERS : []
  );
  const [selectedVendorOrderId, setSelectedVendorOrderId] = useState<string | null>(null);
  const [vendorReviews, setVendorReviews] = useState<VendorReviewItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_VENDOR_REVIEWS : []
  );
  const [vendorPayoutSettings, setVendorPayoutSettings] = useState<VendorPayoutSettings>(INITIAL_VENDOR_PAYOUT_SETTINGS);

  // Organizer Portal Domain States (O01 - O25)
  const [activeOrganizerTab, setActiveOrganizerTabState] = useState<OrganizerTab>(initialInfo.orgTab || 'overview');
  const [organizerProfile, setOrganizerProfile] = useState<OrganizerProfile>(DEFAULT_ORGANIZER_PROFILE);
  const [organizerEvents, setOrganizerEvents] = useState<EventItem[]>(IS_MOCK_FALLBACK ? INITIAL_EVENTS : []);
  const [gateScans, setGateScans] = useState<GateScanRecord[]>(IS_MOCK_FALLBACK ? INITIAL_GATE_SCANS : []);
  const [gateOpen, setGateOpen] = useState<boolean>(true);
  const [organizerRfqs, setOrganizerRfqs] = useState<OrganizerRFQPayload[]>(
    IS_MOCK_FALLBACK ? INITIAL_ORGANIZER_RFQS : []
  );
  const [organizerQuotes, setOrganizerQuotes] = useState<Record<string, OrganizerQuotationComparison[]>>(
    IS_MOCK_FALLBACK ? INITIAL_QUOTATIONS_COMPARISON : {}
  );
  const [organizerOrders, setOrganizerOrders] = useState<OrganizerServiceOrder[]>(
    IS_MOCK_FALLBACK ? INITIAL_ORGANIZER_ORDERS : []
  );
  const [organizerMarketplaceVendors, setOrganizerMarketplaceVendors] = useState<OrganizerMarketplaceVendor[]>([]);
  const [selectedCommandCenterEventId, setSelectedCommandCenterEventId] = useState<number>(1);

  const refreshOrganizerEvents = async (focusEventId?: number) => {
    try {
      const remote = await eventsService.getMyEvents({ limit: 50 });
      setOrganizerEvents(remote);
      const targetId =
        focusEventId && remote.some((event) => event.id === focusEventId)
          ? focusEventId
          : remote.some((event) => event.id === selectedCommandCenterEventId)
            ? selectedCommandCenterEventId
            : remote[0]?.id;
      if (targetId) {
        setSelectedCommandCenterEventId(targetId);
        if (!IS_MOCK_FALLBACK) {
          try {
            const detail = await eventsService.getEventById(targetId);
            if (detail) {
              setOrganizerEvents((prev) =>
                prev.map((event) => (event.id === targetId ? { ...event, ...detail } : event))
              );
            }
          } catch {
            // Keep summary row if detail fetch fails.
          }
        }
      }
      if (!IS_MOCK_FALLBACK) {
        const bookingRows: OrganizerBookingRow[] = [];
        const scans: GateScanRecord[] = [];
        for (const event of remote) {
          try {
            bookingRows.push(...(await organizerOpsService.listEventBookings(event.id, event.title)));
          } catch {
            // Event may not expose bookings until it has sales.
          }
          try {
            scans.push(...(await organizerOpsService.listEventCheckins(event.id, event.title)));
          } catch {
            // Check-in history is optional when the organizer cannot view a draft.
          }
        }
        setOrganizerBookings(bookingRows);
        setGateScans(scans);
      }
      setEvents((prev) => {
        const byId = new Map(prev.map((e) => [e.id, e]));
        for (const item of remote) {
          if (item.status === 'Published' || item.status === 'Active' || !item.status) {
            byId.set(item.id, item);
          }
        }
        return Array.from(byId.values());
      });
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        setOrganizerEvents(INITIAL_EVENTS);
        return;
      }
      showToast(getEventsApiErrorMessage(error, 'Failed to load organizer events'), 'err');
    }
  };

  const refreshOrganizerMarketplace = useCallback(async () => {
    if (!currentUser || currentUser.role !== 'organizer' || IS_MOCK_FALLBACK) return;
    try {
      const rfqs = await organizerMarketplaceService.listRfqs();
      setOrganizerRfqs(rfqs);
      try {
        setOrganizerQuotes(await organizerMarketplaceService.listQuotesForRfqs(rfqs));
      } catch (error) {
        showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to load quotations'), 'err');
      }
    } catch (error) {
      showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to load RFQs'), 'err');
    }
    try {
      setOrganizerOrders(await organizerMarketplaceService.listOrders());
    } catch (error) {
      showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to load service orders'), 'err');
    }
    try {
      setOrganizerMarketplaceVendors(await organizerMarketplaceService.listMarketplaceVendors());
    } catch (error) {
      showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to load marketplace vendors'), 'err');
    }
  }, [currentUser]);

  // Keep organizer profile + portfolio in sync with the live session.
  useEffect(() => {
    if (!currentUser || currentUser.role !== 'organizer') return;
    setOrganizerProfile((prev) => ({
      ...prev,
      name: currentUser.name || prev.name,
      email: currentUser.email || prev.email,
      phone: currentUser.phone || prev.phone,
      organization: currentUser.company || prev.organization,
      avatar: currentUser.avatar || prev.avatar,
    }));
    void refreshOrganizerEvents();
    void refreshOrganizerMarketplace();
    const eventIds = organizerEvents.map((event) => event.id);
    eventIds.forEach((id) => joinGateRoom(id));
    const unsubscribe = onAttendanceUpdate((update) => {
      setGateScans((prev) => [
        {
          id: `live-${update.ticketId}-${update.timestamp}`,
          ticketId: update.ticketId,
          attendeeName: update.attendeeName,
          eventTitle: organizerEvents.find((event) => event.id === update.eventId)?.title || 'Gate',
          tier: '',
          timestamp: new Date(update.timestamp).toLocaleTimeString(),
          status: 'ADMIT',
          gateName: 'Gate',
        },
        ...prev,
      ]);
    });
    return () => {
      unsubscribe();
      eventIds.forEach((id) => leaveGateRoom(id));
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps -- refresh on auth identity only
  }, [currentUser?.id, currentUser?.role]);

  // Sync state when URL pathname/search changes (e.g. Back/Forward or direct link)
  useEffect(() => {
    const parsed = pathToScreen(location.pathname, location.search);
    if (parsed.screen !== screen) {
      setScreen(parsed.screen);
      sessionStorage.setItem('eviq-screen', parsed.screen);
    }
    if (parsed.adminTab && parsed.adminTab !== activeAdminTab) {
      setActiveAdminTabState(parsed.adminTab);
    }
    if (parsed.vendorTab && parsed.vendorTab !== activeVendorTab) {
      setActiveVendorTabState(parsed.vendorTab);
    }
    if (parsed.orgTab && parsed.orgTab !== activeOrganizerTab) {
      setActiveOrganizerTabState(parsed.orgTab);
    }
    if (parsed.params) {
      setScreenParams((prev) => ({ ...prev, ...parsed.params }));
    }
  }, [location.pathname, location.search]);

  const [adminUsers, setAdminUsers] = useState<AdminUserItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_ADMIN_USERS : []
  );
  const [adminKycQueue, setAdminKycQueue] = useState<VendorKYCItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_VENDOR_KYC : []
  );
  const [adminEventsQueue, setAdminEventsQueue] = useState<AdminModerationEvent[]>(
    IS_MOCK_FALLBACK ? INITIAL_MODERATION_EVENTS : []
  );
  const [adminCategories, setAdminCategories] = useState<AdminCategoryItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_ADMIN_CATEGORIES : []
  );
  const [adminDisputes, setAdminDisputes] = useState<AdminDisputeItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_ADMIN_DISPUTES : []
  );
  const [adminBroadcasts, setAdminBroadcasts] = useState<AdminBroadcastItem[]>(
    IS_MOCK_FALLBACK ? INITIAL_ADMIN_BROADCASTS : []
  );
  const [adminMetrics, setAdminMetrics] = useState<AdminSystemHealthMetrics>(
    IS_MOCK_FALLBACK
      ? INITIAL_ADMIN_SYSTEM_METRICS
      : {
          apiLatencyMs: 0,
          apiSuccessRate: 0,
          aiLatencyMs: 0,
          aiUptimePercent: 0,
          aiExtractionAccuracy: 0,
          gateCheckinAvgMs: 0,
          gateThroughputPerMin: 0,
          activeGateSockets: 0,
          totalCheckinsToday: 0,
          dbPoolUsagePercent: 0,
          memoryUsagePercent: 0,
        }
  );
  const [adminOverview, setAdminOverview] = useState<AdminLiveOverview>(EMPTY_ADMIN_LIVE_OVERVIEW);
  const [adminSettings, setAdminSettings] = useState<AdminSystemSettings>(
    IS_MOCK_FALLBACK ? INITIAL_ADMIN_SETTINGS : { ...INITIAL_ADMIN_SETTINGS, aiApiKeyMasked: '—' }
  );

  const refreshAdminUsers = useCallback(async () => {
    try {
      const users = await adminService.listUsers();
      setAdminUsers(users);
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        setAdminUsers(INITIAL_ADMIN_USERS);
        return;
      }
      showToast(getAdminApiErrorMessage(error, 'Failed to load users'), 'err');
    }
  }, []);

  const refreshAdminPortal = async () => {
    await refreshAdminUsers();
    try {
      const kyc = await adminService.listKycQueue();
      setAdminKycQueue(kyc);
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        setAdminKycQueue(INITIAL_VENDOR_KYC);
      } else {
        showToast(getAdminApiErrorMessage(error, 'Failed to load KYC queue'), 'err');
      }
    }
    try {
      const eventsQueue = await adminService.listModerationEvents();
      setAdminEventsQueue(eventsQueue);
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        setAdminEventsQueue(INITIAL_MODERATION_EVENTS);
      } else {
        showToast(getAdminApiErrorMessage(error, 'Failed to load moderation queue'), 'err');
      }
    }
    if (IS_MOCK_FALLBACK) return;
    try {
      setAdminCategories(await adminService.listCategories());
    } catch (error) {
      showToast(getAdminApiErrorMessage(error, 'Failed to load categories'), 'err');
    }
    try {
      setAdminDisputes(await adminService.listDisputes());
    } catch (error) {
      showToast(getAdminApiErrorMessage(error, 'Failed to load disputes'), 'err');
    }
    try {
      const snapshot = await adminService.getAnalyticsSnapshot();
      setAdminMetrics(snapshot.metrics);
      setAdminOverview(snapshot.overview);
    } catch (error) {
      showToast(getAdminApiErrorMessage(error, 'Failed to load system health'), 'err');
    }
  };

  const refreshAdminHealth = async () => {
    if (IS_MOCK_FALLBACK) return;
    try {
      const snapshot = await adminService.getAnalyticsSnapshot();
      setAdminMetrics(snapshot.metrics);
      setAdminOverview(snapshot.overview);
    } catch (error) {
      showToast(getAdminApiErrorMessage(error, 'Failed to load system health'), 'err');
    }
  };

  useEffect(() => {
    if (!currentUser || currentUser.role !== 'admin') return;
    void refreshAdminPortal();
    // eslint-disable-next-line react-hooks/exhaustive-deps -- refresh on admin identity only
  }, [currentUser?.id, currentUser?.role]);

  useEffect(() => {
    if (!selectedAdminEventId || currentUser?.role !== 'admin') return;
    let cancelled = false;
    (async () => {
      try {
        const detail = await adminService.getModerationEvent(selectedAdminEventId);
        if (!cancelled && detail) {
          setAdminEventsQueue((prev) =>
            prev.map((ev) => (ev.id === detail.id ? { ...ev, ...detail } : ev))
          );
        }
      } catch {
        // Keep list row if detail fetch fails.
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [selectedAdminEventId, currentUser?.role]);

  const setActiveAdminTab = (tab: AdminTab, params?: Record<string, unknown>) => {
    setActiveAdminTabState(tab);
    if (params?.userId) setSelectedAdminUserId(params.userId as string);
    if (params?.kycId) setSelectedAdminKycId(params.kycId as string);
    if (params?.eventId) setSelectedAdminEventId(params.eventId as number);
    const targetPath = `/admin/${tab}`;
    if (location.pathname !== targetPath) {
      navigate(targetPath);
    }
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const addAdminUser = (
    userData: Omit<AdminUserItem, 'id' | 'joinedDate'> & { id?: string; password: string }
  ) => {
    void (async () => {
      try {
        const created = await adminService.createUser({
          name: userData.name,
          email: userData.email,
          phone: userData.phone,
          role: userData.role,
          password: userData.password,
        });
        if (!userData.active) {
          await adminService.setUserStatus(created.id, 'SUSPENDED', 'Created as suspended by Super Admin');
        }
        await refreshAdminUsers();
        showToast(`User ${created.name} created successfully`, 'ok');
      } catch (error) {
        showToast(getAdminApiErrorMessage(error, 'Failed to create user'), 'err');
      }
    })();
  };

  const toggleUserStatus = (userId: string, reason?: string) => {
    void (async () => {
      const target = adminUsers.find((u) => u.id === userId);
      if (!target) return;
      try {
        await adminService.setUserStatus(userId, target.active ? 'SUSPENDED' : 'ACTIVE', reason);
        setAdminUsers((prev) =>
          prev.map((u) => {
            if (u.id !== userId) return u;
            const newActive = !u.active;
            const newLog: import('../types').AdminAuditLogEntry = {
              id: `LOG-${Date.now()}`,
              action: newActive ? 'Account Reactivated' : 'Account Suspended',
              actionAr: newActive ? 'إلغاء تجميد الحساب' : 'تجميد الحساب',
              timestamp: new Date().toISOString().replace('T', ' ').slice(0, 16),
              details: newActive
                ? 'Access reactivated by Super Admin'
                : `Suspended by Super Admin. Reason: ${reason || 'Governance review'}`,
              detailsAr: newActive
                ? 'إلغاء التجميد من قبل المشرف العام'
                : `تم التجميد من المشرف العام. السبب: ${reason || 'مراجعة حوكمة'}`,
              actor: 'Super Admin',
            };
            return {
              ...u,
              active: newActive,
              suspendedReason: newActive ? undefined : reason,
              auditLog: [newLog, ...u.auditLog],
            };
          })
        );
        showToast(`User status updated successfully`, 'ok');
      } catch (error) {
        showToast(getAdminApiErrorMessage(error, 'Failed to update user status'), 'err');
      }
    })();
  };

  const reviewKyc = (
    kycId: string,
    status: 'VERIFIED' | 'REJECTED' | 'REVISION_REQUESTED',
    notes?: string
  ) => {
    void (async () => {
      try {
        await adminService.reviewKyc(kycId, status, notes);
        setAdminKycQueue((prev) =>
          prev.map((item) => {
            if (item.id === kycId) {
              return {
                ...item,
                status,
                reviewedAt: new Date().toISOString().replace('T', ' ').slice(0, 16),
                rejectionReason: status === 'REJECTED' ? notes : undefined,
                revisionNotes: status === 'REVISION_REQUESTED' ? notes : undefined,
              };
            }
            return item;
          })
        );

        const target = adminKycQueue.find((k) => k.id === kycId);
        showToast(
          status === 'VERIFIED'
            ? `Vendor ${target?.companyName || ''} successfully verified!`
            : status === 'REVISION_REQUESTED'
            ? `Revision requested with notes sent to vendor`
            : `KYC submission rejected`,
          status === 'VERIFIED' ? 'ok' : 'info'
        );
      } catch (error) {
        showToast(getAdminApiErrorMessage(error, 'Failed to review KYC'), 'err');
      }
    })();
  };

  const moderateEvent = (
    eventId: number,
    status: 'Approved' | 'Rejected' | 'Cancelled',
    notes?: string
  ) => {
    void (async () => {
      try {
        if (status === 'Approved') {
          await adminService.reviewEvent(eventId, 'APPROVE');
        } else if (status === 'Rejected') {
          await adminService.reviewEvent(eventId, 'REJECT', notes);
        } else {
          await adminService.cancelEvent(eventId, notes || 'Administrative emergency suspension');
        }

        setAdminEventsQueue((prev) =>
          prev.map((ev) => {
            if (ev.id === eventId) {
              return {
                ...ev,
                status,
                rejectionNotes: notes,
              };
            }
            return ev;
          })
        );

        if (status === 'Approved') {
          showToast(`Event "${eventId}" approved. The organizer can publish it next.`, 'ok');
        } else {
          showToast(`Event decision saved (${status})`, 'info');
        }
      } catch (error) {
        showToast(getAdminApiErrorMessage(error, 'Failed to moderate event'), 'err');
      }
    })();
  };

  const addCategory = (cat: Omit<AdminCategoryItem, 'id'>) => {
    if (!IS_MOCK_FALLBACK) {
      void (async () => {
        try {
          await adminService.createCategory(cat);
          setAdminCategories(await adminService.listCategories());
          showToast(`Category "${cat.name}" added successfully!`, 'ok');
        } catch (error) {
          showToast(getAdminApiErrorMessage(error, 'Failed to create category'), 'err');
        }
      })();
      return;
    }
    const newCat: AdminCategoryItem = {
      ...cat,
      id: `CAT-${Date.now()}`,
    };
    setAdminCategories((prev) => [...prev, newCat]);
    showToast(`Category "${cat.name}" added successfully!`, 'ok');
  };

  const toggleCategoryActive = (id: string) => {
    if (!IS_MOCK_FALLBACK) {
      showToast('Category availability is managed by the taxonomy and has no disable flag.', 'info');
      return;
    }
    setAdminCategories((prev) =>
      prev.map((c) => (c.id === id ? { ...c, active: !c.active } : c))
    );
  };

  const updateDisputeStatus = (
    id: string,
    status: 'Open' | 'In Progress' | 'Resolved',
    note?: string
  ) => {
    if (!IS_MOCK_FALLBACK) {
      void (async () => {
        try {
          await adminService.updateDispute(id, status, note);
          setAdminDisputes(await adminService.listDisputes());
          showToast(`Dispute #${id} updated to ${status}`, 'ok');
        } catch (error) {
          showToast(getAdminApiErrorMessage(error, 'Failed to update dispute'), 'err');
        }
      })();
      return;
    }
    setAdminDisputes((prev) =>
      prev.map((d) => {
        if (d.id === id) {
          const newEntry = note
            ? {
                id: `TL-${Date.now()}`,
                author: 'Super Admin',
                role: 'admin' as Role,
                message: note,
                timestamp: new Date().toISOString().replace('T', ' ').slice(0, 16),
              }
            : undefined;
          return {
            ...d,
            status,
            updatedAt: new Date().toISOString().replace('T', ' ').slice(0, 16),
            resolutionNotes: status === 'Resolved' && note ? note : d.resolutionNotes,
            timeline: newEntry ? [...d.timeline, newEntry] : d.timeline,
          };
        }
        return d;
      })
    );
    showToast(`Dispute #${id} updated to ${status}`, 'ok');
  };

  const sendBroadcast = (broadcast: Omit<AdminBroadcastItem, 'id' | 'sentAt'>) => {
    if (!IS_MOCK_FALLBACK) {
      void (async () => {
        try {
          const sent = await adminService.sendBroadcast(broadcast);
          setAdminBroadcasts((prev) => [sent, ...prev]);
          showToast(`Broadcast notification sent to ${sent.recipientsCount} users!`, 'ok');
        } catch (error) {
          showToast(getAdminApiErrorMessage(error, 'Failed to send broadcast'), 'err');
        }
      })();
      return;
    }
    const newBroadcast: AdminBroadcastItem = {
      ...broadcast,
      id: `BRD-${Date.now()}`,
      sentAt: new Date().toISOString().replace('T', ' ').slice(0, 16),
    };
    setAdminBroadcasts((prev) => [newBroadcast, ...prev]);
    showToast(`Broadcast notification sent to ${broadcast.recipientsCount} users!`, 'ok');
  };

  const updateAdminSettings = (settings: Partial<AdminSystemSettings>) => {
    setAdminSettings((prev) => ({ ...prev, ...settings }));
    showToast(
      IS_MOCK_FALLBACK
        ? 'Platform settings updated successfully'
        : 'Settings saved for this session. The API has no settings store.',
      'ok'
    );
  };

  // -------------------------------------------------------------
  // Vendor Domain Action Handlers (V01 - V16)
  // -------------------------------------------------------------
  const refreshVendorPortal = useCallback(async () => {
    if (!currentUser || currentUser.role !== 'vendor') return;
    try {
      const profile = await vendorService.getProfile(currentUser.id, currentUser);
      setVendorProfile((prev) => ({
        ...profile,
        crNumber: prev.crNumber && prev.crNumber !== '—' && prev.crNumber !== INITIAL_VENDOR_PROFILE.crNumber
          ? prev.crNumber
          : profile.crNumber,
        taxNumber: prev.taxNumber && prev.taxNumber !== '—' && prev.taxNumber !== INITIAL_VENDOR_PROFILE.taxNumber
          ? prev.taxNumber
          : profile.taxNumber,
      }));
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load vendor profile'), 'err');
      }
    }
    try {
      setVendorServices(await vendorService.listCatalog());
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load catalog'), 'err');
      }
    }
    let quotations: VendorQuotationItem[] = [];
    try {
      quotations = await vendorService.listQuotations();
      setVendorQuotations(quotations);
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load quotations'), 'err');
      }
    }
    try {
      const quotedIds = new Set(quotations.map((quote) => quote.rfqId));
      setVendorRfqs(await vendorService.listRfqs(quotedIds));
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load RFQs'), 'err');
      }
    }
    try {
      setVendorOrders(await vendorService.listOrders());
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load service orders'), 'err');
      }
    }
    try {
      setVendorReviews(await vendorService.listReviews());
    } catch (error) {
      if (!IS_MOCK_FALLBACK) {
        showToast(getVendorApiErrorMessage(error, 'Failed to load reviews'), 'err');
      }
    }
  }, [currentUser]);

  useEffect(() => {
    if (!currentUser || currentUser.role !== 'vendor' || IS_MOCK_FALLBACK) return;
    void refreshVendorPortal();
    void getVendorDashboard()
      .then((snapshot) => {
        setVendorDashboard({
          winRate: snapshot.winRate,
          completedRevenue: snapshot.completedRevenue,
          completedOrders: snapshot.completedOrders,
          reviewsCount: snapshot.reviewsCount,
        });
        setVendorProfile((prev) => ({
          ...prev,
          totalEarnings: snapshot.completedRevenue,
          activeOrdersCount: snapshot.activeOrders,
          completedOrdersCount: snapshot.completedOrders,
          averageRating: snapshot.ratingAverage ?? prev.averageRating,
          totalReviews: snapshot.reviewsCount,
        }));
      })
      .catch(() => setVendorDashboard(null));
  }, [currentUser?.id, currentUser?.role, refreshVendorPortal]);

  const setActiveVendorTab = (tab: VendorTab, params?: Record<string, unknown>) => {
    setActiveVendorTabState(tab);
    if (params?.rfqId) setSelectedVendorRfqId(params.rfqId as string);
    if (params?.orderId) setSelectedVendorOrderId(params.orderId as string);
    if (params?.quoteId) setSelectedQuotationId(params.quoteId as string);
    const targetPath = `/vendor/${tab}`;
    if (location.pathname !== targetPath) {
      navigate(targetPath);
    }
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const updateVendorProfile = (updates: Partial<VendorCompanyProfile>) => {
    setVendorProfile((prev) => ({ ...prev, ...updates }));
    if (!IS_MOCK_FALLBACK && currentUser) {
      void accountService
        .updateMe(
          {
            name: currentUser.name,
            phone: updates.phone,
            company: updates.name,
            city: updates.address,
          },
          currentUser
        )
        .then(() => showToast('تم حفظ تحديثات الملف التعريفي للشركة', 'ok'))
        .catch((error) => showToast(getAccountApiErrorMessage(error, 'Failed to save company profile'), 'err'));
      return;
    }
    showToast('تم حفظ تحديثات الملف التعريفي للشركة', 'ok');
  };

  const setVendorKycStatus = (status: KYCStatus) => {
    if (!IS_MOCK_FALLBACK) {
      void refreshVendorPortal();
      showToast('حالة التوثيق تُحدَّث من مراجعة الإدارة', 'info');
      return;
    }
    setVendorProfile((prev) => ({ ...prev, kycStatus: status }));
    showToast(`تم تبديل حالة التوثيق إلى: ${status}`, status === 'VERIFIED' ? 'ok' : 'info');
  };

  const submitVendorKyc = async (commercialRegister: File, taxCard: File) => {
    if (IS_MOCK_FALLBACK) {
      setVendorProfile((prev) => ({
        ...prev,
        kycStatus: 'PENDING',
        kycSubmittedAt: new Date().toISOString(),
      }));
      showToast('تم إرسال مستندات التوثيق للمراجعة', 'ok');
      return;
    }
    try {
      await vendorService.submitKyc(commercialRegister, taxCard);
      await refreshVendorPortal();
      showToast('تم إرسال مستندات التوثيق للمراجعة', 'ok');
    } catch (error) {
      showToast(getVendorApiErrorMessage(error, 'Failed to submit KYC documents'), 'err');
      throw error;
    }
  };

  const openVendorKycDocument = async (type: 'commercial-register' | 'tax-card') => {
    if (IS_MOCK_FALLBACK) {
      showToast('معاينة المستند متاحة بعد ربط التوثيق', 'info');
      return;
    }
    try {
      const url = await vendorService.getKycDocumentUrl(type);
      if (!url) {
        showToast('المستند غير متاح', 'err');
        return;
      }
      window.open(url, '_blank', 'noopener,noreferrer');
    } catch (error) {
      showToast(getVendorApiErrorMessage(error, 'Failed to open KYC document'), 'err');
    }
  };

  const addVendorService = (service: Omit<VendorServiceItem, 'id'>) => {
    if (IS_MOCK_FALLBACK) {
      const newService: VendorServiceItem = {
        ...service,
        id: `srv_${Date.now()}`,
      };
      setVendorServices((prev) => [newService, ...prev]);
      showToast('تمت إضافة الخدمة إلى الكتالوج بنجاح', 'ok');
      return;
    }
    void (async () => {
      try {
        await vendorService.addCatalogItem(service);
        setVendorServices(await vendorService.listCatalog());
        showToast('تمت إضافة الخدمة إلى الكتالوج بنجاح', 'ok');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to add catalog service'), 'err');
      }
    })();
  };

  const updateVendorService = (id: string, updates: Partial<VendorServiceItem>) => {
    if (IS_MOCK_FALLBACK) {
      setVendorServices((prev) =>
        prev.map((s) => (s.id === id ? { ...s, ...updates } : s))
      );
      showToast('تم تحديث بيانات الخدمة', 'ok');
      return;
    }
    void (async () => {
      try {
        await vendorService.updateCatalogItem(id, updates);
        setVendorServices(await vendorService.listCatalog());
        showToast('تم تحديث بيانات الخدمة', 'ok');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to update catalog service'), 'err');
      }
    })();
  };

  const deleteVendorService = (id: string) => {
    if (IS_MOCK_FALLBACK) {
      setVendorServices((prev) => prev.filter((s) => s.id !== id));
      showToast('تم حذف الخدمة من الكتالوج', 'info');
      return;
    }
    void (async () => {
      try {
        await vendorService.deleteCatalogItem(id);
        setVendorServices(await vendorService.listCatalog());
        showToast('تم حذف الخدمة من الكتالوج', 'info');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to delete catalog service'), 'err');
      }
    })();
  };

  const toggleVendorServiceActive = (id: string) => {
    const current = vendorServices.find((service) => service.id === id);
    if (IS_MOCK_FALLBACK || !current) {
      setVendorServices((prev) =>
        prev.map((s) => (s.id === id ? { ...s, isActive: !s.isActive } : s))
      );
      return;
    }
    void (async () => {
      try {
        await vendorService.updateCatalogItem(id, { isActive: !current.isActive });
        setVendorServices(await vendorService.listCatalog());
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to update catalog service'), 'err');
      }
    })();
  };

  const submitQuotation = (quotation: Omit<VendorQuotationItem, 'id' | 'submittedAt' | 'status'>) => {
    if (IS_MOCK_FALLBACK) {
      const newQuote: VendorQuotationItem = {
        ...quotation,
        id: `quot_${Date.now()}`,
        submittedAt: new Date().toISOString(),
        status: 'PENDING',
      };
      setVendorQuotations((prev) => [newQuote, ...prev]);
      setVendorRfqs((prev) =>
        prev.map((r) => (r.id === quotation.rfqId ? { ...r, hasQuoted: true, status: 'QUOTED' } : r))
      );
      showToast('تم تقديم عرض السعر للمنظم بنجاح!', 'ok');
      return;
    }
    void (async () => {
      try {
        await vendorService.submitQuotation(quotation);
        await refreshVendorPortal();
        showToast('تم تقديم عرض السعر للمنظم بنجاح!', 'ok');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to submit quotation'), 'err');
      }
    })();
  };

  const withdrawQuotation = (id: string) => {
    if (IS_MOCK_FALLBACK) {
      setVendorQuotations((prev) => prev.filter((q) => q.id !== id));
      showToast('تم سحب عرض السعر', 'info');
      return;
    }
    void (async () => {
      try {
        await vendorService.withdrawQuotation(id);
        await refreshVendorPortal();
        showToast('تم سحب عرض السعر', 'info');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to withdraw quotation'), 'err');
      }
    })();
  };

  const updateServiceOrderStatus = (orderId: string, status: ServiceOrderStatus) => {
    if (IS_MOCK_FALLBACK) {
      setVendorOrders((prev) =>
        prev.map((o) => (o.id === orderId ? { ...o, status } : o))
      );
      showToast(`تم تحديث حالة أمر التشغيل إلى ${status}`, 'ok');
      return;
    }
    void (async () => {
      try {
        await vendorService.updateOrderStatus(orderId, status);
        setVendorOrders(await vendorService.listOrders());
        showToast(`تم تحديث حالة أمر التشغيل إلى ${status}`, 'ok');
      } catch (error) {
        showToast(getVendorApiErrorMessage(error, 'Failed to update service order'), 'err');
      }
    })();
  };

  const toggleOrderMilestone = (orderId: string, milestoneId: string) => {
    setVendorOrders((prev) =>
      prev.map((order) => {
        if (order.id !== orderId) return order;
        const updatedMilestones = order.milestones.map((m) =>
          m.id === milestoneId ? { ...m, isCompleted: !m.isCompleted, completedAt: !m.isCompleted ? new Date().toISOString() : undefined } : m
        );
        const completedCount = updatedMilestones.filter((m) => m.isCompleted).length;
        const progressPercent = Math.round((completedCount / updatedMilestones.length) * 100);
        return {
          ...order,
          milestones: updatedMilestones,
          progressPercent,
          status: progressPercent === 100 ? 'COMPLETED' : order.status,
        };
      })
    );
  };

  const addOrderNote = (orderId: string, text: string) => {
    setVendorOrders((prev) =>
      prev.map((o) => {
        if (o.id !== orderId) return o;
        return {
          ...o,
          notes: [
            ...o.notes,
            {
              id: `note_${Date.now()}`,
              author: vendorProfile.name,
              text,
              timestamp: new Date().toISOString(),
            },
          ],
        };
      })
    );
    showToast('تمت إضافة الملاحظة لأمر التشغيل', 'ok');
  };

  const replyToVendorReview = (reviewId: string, replyText: string) => {
    setVendorReviews((prev) =>
      prev.map((r) =>
        r.id === reviewId
          ? { ...r, vendorReply: { text: replyText, date: new Date().toISOString() } }
          : r
      )
    );
    showToast('تم نشر الرد على التقييم بنجاح', 'ok');
  };

  const updateVendorPayoutSettings = (settings: Partial<VendorPayoutSettings>) => {
    setVendorPayoutSettings((prev) => ({ ...prev, ...settings }));
    showToast(
      IS_MOCK_FALLBACK
        ? 'تم حفظ إعدادات الحساب البنكي والتحويلات'
        : 'لا يوجد مخزن لإعدادات التحويل في الخادم. لن تُحفظ هذه القيم كبيانات حقيقية.',
      IS_MOCK_FALLBACK ? 'ok' : 'info'
    );
  };

  // --------------------------------------------------------------------------
  // Organizer Domain Actions (O01 - O25)
  // --------------------------------------------------------------------------
  const setActiveOrganizerTab = (tab: OrganizerTab, params?: Record<string, unknown>) => {
    setActiveOrganizerTabState(tab);
    if (params?.eventId) setSelectedCommandCenterEventId(params.eventId as number);
    const targetPath = `/organizer/${tab}`;
    if (location.pathname !== targetPath) {
      navigate(targetPath);
    }
  };

  const updateOrganizerProfile = (updates: Partial<OrganizerProfile>) => {
    setOrganizerProfile((prev) => ({ ...prev, ...updates }));
    if (!IS_MOCK_FALLBACK && currentUser) {
      void accountService
        .updateMe(
          {
            name: updates.name || currentUser.name,
            phone: updates.phone,
            company: updates.organization,
          },
          currentUser
        )
        .then(() => showToast('تم تحديث الملف التعريفي للمنظم بنجاح', 'ok'))
        .catch((error) => showToast(getAccountApiErrorMessage(error, 'Failed to save organizer profile'), 'err'));
      return;
    }
    showToast('تم تحديث الملف التعريفي للمنظم بنجاح', 'ok');
  };

  const toggleGate = () => {
    setGateOpen((prev) => {
      const next = !prev;
      showToast(next ? 'تم استئناف تشغيل البوابة ومسح التذاكر' : 'تم إيقاف البوابة مؤقتاً', next ? 'ok' : 'info');
      return next;
    });
  };

  const verifyGateTicket = async (
    code: string
  ): Promise<{ status: 'ADMIT' | 'DUPLICATE' | 'INVALID'; reason?: string; ticket?: DigitalTicket }> => {
    if (!gateOpen) {
      showToast('البوابة متوقفة مؤقتاً عن استقبال الحضور!', 'err');
      return { status: 'INVALID', reason: 'Gate is paused by operations team.' };
    }

    const cleanCode = code.trim();
    const nowTime = new Date().toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' });

    try {
      const result = await ticketsService.verifyGateQR(cleanCode);
      const status: 'ADMIT' | 'DUPLICATE' | 'INVALID' =
        result.code === 'ADMIT' ? 'ADMIT' : result.code === 'DUPLICATE' ? 'DUPLICATE' : 'INVALID';

      const invalidReasonLabels: Record<
        string,
        { attendeeLabel: string; tierLabel: string; toastMessage: string }
      > = {
        NOT_OPEN_YET: {
          attendeeLabel: 'بوابة الدخول لم تفتح بعد',
          tierLabel: 'لم يفتح بعد',
          toastMessage: 'بوابة الدخول لم تفتح بعد لهذا الحدث.',
        },
        EXPIRED: {
          attendeeLabel: 'تذكرة منتهية الصلاحية',
          tierLabel: 'منتهية',
          toastMessage: 'انتهت صلاحية التذكرة لأن الفعالية قد انتهت.',
        },
        CANCELLED: {
          attendeeLabel: 'تذكرة ملغاة',
          tierLabel: 'ملغاة',
          toastMessage: 'هذه التذكرة ملغاة ولا يمكن الدخول بها.',
        },
        NOT_YOUR_EVENT: {
          attendeeLabel: 'تذكرة لفعالية أخرى',
          tierLabel: 'فعالية أخرى',
          toastMessage: 'هذه التذكرة تخص فعالية منظم آخر.',
        },
      };
      const reasonMeta =
        (result.reason && invalidReasonLabels[result.reason]) ||
        (result.code === 'REVOKED' ? invalidReasonLabels.CANCELLED : undefined);

      const scanRecord: GateScanRecord = {
        id: `scan_${Date.now()}`,
        ticketId: result.ticket?.qrToken || cleanCode || 'UNKNOWN-HASH',
        attendeeName:
          result.attendeeName ||
          result.ticket?.attendeeName ||
          (status === 'INVALID'
            ? reasonMeta?.attendeeLabel || 'غير معروف (تذكرة غير مسجلة)'
            : 'Attendee'),
        eventTitle: result.ticket?.eventTitle || 'Gate Scan',
        tier:
          result.ticket?.tierName ||
          (status === 'INVALID' ? reasonMeta?.tierLabel || 'غير صالحة' : ''),
        timestamp: nowTime,
        status,
        ...(status !== 'ADMIT'
          ? { rejectionReason: result.message || result.reason || result.code }
          : {}),
        gateName: 'Gate A - Smart Scan',
      };
      setGateScans((prev) => [scanRecord, ...prev]);

      if (status === 'ADMIT' && result.ticket?.id) {
        setTickets((prev) =>
          prev.map((t) =>
            t.id === result.ticket!.id || t.qrToken === cleanCode ? { ...t, status: 'Used' } : t
          )
        );
        showToast(`مرحباً بك ${scanRecord.attendeeName}! تم التحقق بنجاح.`, 'ok');
        return { status: 'ADMIT', ticket: { ...result.ticket, status: 'Used' } };
      }

      if (status === 'DUPLICATE') {
        showToast('تنبيه أمني: التذكرة مستخدمة مسبقاً! تم رفض الدخول المتكرر.', 'err');
        return { status: 'DUPLICATE', reason: result.message || result.reason };
      }

      showToast(reasonMeta?.toastMessage || 'تذكرة غير صالحة! تم رفض الدخول.', 'err');
      return { status: 'INVALID', reason: result.message || result.reason };
    } catch (error) {
      showToast(getTicketsApiErrorMessage(error, 'Check-in failed'), 'err');
      return { status: 'INVALID', reason: getTicketsApiErrorMessage(error, 'Check-in failed') };
    }
  };

  const createOrganizerRFQ = async (
    rfqData: Omit<OrganizerRFQPayload, 'id' | 'rfqCode' | 'createdAt' | 'quotationsReceivedCount' | 'status'>
  ): Promise<boolean> => {
    if (!IS_MOCK_FALLBACK) {
      if (!getAccessToken()) {
        showToast('يلزم تسجيل الدخول كمنظم لطرح طلب عرض سعر.', 'err');
        go('auth');
        return false;
      }
      const event =
        organizerEvents.find((item) => item.id === rfqData.eventId) ||
        events.find((item) => item.id === rfqData.eventId);
      if (!event) {
        showToast('اختر فعالية يملكها المنظم قبل طرح الطلب.', 'err');
        return false;
      }
      try {
        await organizerMarketplaceService.createRfq(rfqData, event);
        await refreshOrganizerMarketplace();
        showToast('تم نشر طلب الـ RFQ بنجاح وإخطار الموردين المؤهلين!', 'ok');
        return true;
      } catch (error) {
        showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to create RFQ'), 'err');
        return false;
      }
    }

    const newId = `rfq-${Date.now()}`;
    const newCode = `RFQ-2026-${Math.floor(1000 + Math.random() * 9000)}`;
    const newRfq: OrganizerRFQPayload = {
      ...rfqData,
      id: newId,
      rfqCode: newCode,
      status: 'OPEN',
      quotationsReceivedCount: 0,
      createdAt: new Date().toISOString().split('T')[0],
    };

    setOrganizerRfqs((prev) => [newRfq, ...prev]);

    // Two-Way Sync: immediately add to vendorRfqs so vendors see this new opportunity!
    const vendorOpportunity: VendorRFQItem = {
      id: newId,
      rfqCode: newCode,
      eventTitle: rfqData.eventTitle,
      eventTitleAr: rfqData.eventTitle,
      organizerName: organizerProfile.name,
      organizerAvatar: organizerProfile.avatar,
      organizerEmail: organizerProfile.email,
      organizerPhone: organizerProfile.phone,
      category: rfqData.category,
      categoryAr: rfqData.categoryAr,
      requiredServices: rfqData.items.map((i) => i.name),
      requiredServicesAr: rfqData.items.map((i) => i.name),
      eventDate: rfqData.eventDate,
      eventLocation: 'Cairo International Convention Center - CICC',
      eventCity: 'Cairo',
      estimatedBudgetMax: rfqData.budgetMax,
      deadline: rfqData.deadline,
      aiMatchScore: 94,
      matchReasons: ['تطابق تام مع تصنيف الخدمات المطلوب', 'تغطية للمدينة وتاريخ الفعالية'],
      matchReasonsAr: ['تطابق تام مع تصنيف الخدمات المطلوب', 'تغطية للمدينة وتاريخ الفعالية'],
      status: 'NEW',
      scopeDescription: rfqData.items.map((i) => `${i.name} (الكمية: ${i.qty} ${i.unit}) - ${i.specs}`).join('\n'),
      scopeDescriptionAr: rfqData.items.map((i) => `${i.name} (الكمية: ${i.qty} ${i.unit}) - ${i.specs}`).join('\n'),
      requirementsList: rfqData.items.map((i) => i.name),
      requirementsListAr: rfqData.items.map((i) => i.name),
      expectedAttendees: 500,
      hasQuoted: false,
    };
    setVendorRfqs((prev) => [vendorOpportunity, ...prev]);

    showToast(`تم نشر طلب الـ RFQ بنجاح برقم ${newCode} وإخطار الموردين المؤهلين!`, 'ok');
    return true;
  };

  const awardQuotationContract = async (rfqId: string, quoteId: string): Promise<boolean> => {
    if (!IS_MOCK_FALLBACK) {
      try {
        await organizerMarketplaceService.awardQuotation(rfqId, quoteId);
        await refreshOrganizerMarketplace();
        showToast('تهانينا! تمت ترسية العقد وإصدار أمر التنفيذ.', 'ok');
        return true;
      } catch (error) {
        showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to award quotation'), 'err');
        return false;
      }
    }

    // 1. Update quotation status to ACCEPTED
    let selectedQuote: OrganizerQuotationComparison | undefined;
    setOrganizerQuotes((prev) => {
      const quotesForRfq = prev[rfqId] || [];
      const updated = quotesForRfq.map((q) => {
        if (q.id === quoteId) {
          selectedQuote = q;
          return { ...q, status: 'ACCEPTED' as const };
        }
        return { ...q, status: 'REJECTED' as const };
      });
      return { ...prev, [rfqId]: updated };
    });

    // 2. Update RFQ status to AWARDED
    setOrganizerRfqs((prev) =>
      prev.map((r) => (r.id === rfqId ? { ...r, status: 'AWARDED' } : r))
    );

    // 3. Create Organizer Service Order
    const currentRfq = organizerRfqs.find((r) => r.id === rfqId);
    const newOrderCode = `ORD-2026-${Math.floor(1000 + Math.random() * 9000)}`;
    const newOrderId = `ord-${Date.now()}`;
    const newOrder: OrganizerServiceOrder = {
      id: newOrderId,
      orderCode: newOrderCode,
      rfqId,
      quotationId: quoteId,
      eventId: currentRfq?.eventId || 1,
      eventTitle: currentRfq?.eventTitle || 'Tech Summit Cairo 2026',
      vendorId: selectedQuote?.vendorId || 'ven-1',
      vendorName: selectedQuote?.vendorName || 'SoundWave Egypt',
      vendorPhone: '+20 102 334 4556',
      vendorEmail: 'contracts@vendor.eg',
      category: currentRfq?.category || 'Sound & Audio',
      categoryAr: currentRfq?.categoryAr || 'الصوتيات والأنظمة الصوتية',
      totalAmount: selectedQuote?.proposedPrice || 42000,
      status: 'IN_PROGRESS',
      currentMilestone: 'Contract Signed & Advance Payment Confirmed',
      currentMilestoneAr: 'توقيع العقد وسداد الدفعة المقدمة',
      progressPercent: 25,
      startDate: new Date().toISOString().split('T')[0],
      completionDate: currentRfq?.eventDate || '2026-06-06',
      milestones: [
        { id: 'm1', title: 'Contract Signed & Advance Payment', titleAr: 'توقيع العقد وسداد الدفعة المقدمة', completed: true, dueDate: '2026-03-25' },
        { id: 'm2', title: 'Technical Site Survey & Floorplan Check', titleAr: 'المعاينة الميدانية ومطابقة المخطط الهندسي', completed: false, dueDate: '2026-04-10' },
        { id: 'm3', title: 'Equipment Warehouse Staging', titleAr: 'تجهيز واختبار المعدات بالمخازن', completed: false, dueDate: '2026-06-04' },
        { id: 'm4', title: 'On-site Rigging & Live Audio Run', titleAr: 'التركيب الميداني والتشغيل الحي', completed: false, dueDate: '2026-06-06' },
      ],
      deliverablesAccepted: false,
      reviewed: false,
    };
    setOrganizerOrders((prev) => [newOrder, ...prev]);

    // Two-way sync: Add to vendorOrders!
    const newVendorOrder: VendorServiceOrderItem = {
      id: newOrderId,
      orderNumber: newOrderCode,
      rfqId,
      quotationId: quoteId,
      eventTitle: currentRfq?.eventTitle || 'Tech Summit Cairo 2026',
      eventTitleAr: 'قمة القاهرة للتكنولوجيا 2026',
      organizerName: organizerProfile.name,
      organizerPhone: organizerProfile.phone,
      organizerEmail: organizerProfile.email,
      venueName: 'Cairo International Convention Center - CICC',
      venueCity: 'Cairo',
      eventDate: currentRfq?.eventDate || '2026-06-06',
      contractValue: selectedQuote?.proposedPrice || 42000,
      paidAmount: Math.round((selectedQuote?.proposedPrice || 42000) * 0.4),
      status: 'IN_PROGRESS',
      progressPercent: 25,
      milestones: [
        { id: 'm1', title: 'Contract Signed & Advance Payment', titleAr: 'توقيع العقد وسداد الدفعة المقدمة', isCompleted: true, completedAt: new Date().toISOString(), dueDate: '2026-03-25' },
        { id: 'm2', title: 'Technical Site Survey & Floorplan Check', titleAr: 'المعاينة الميدانية ومطابقة المخطط الهندسي', isCompleted: false, dueDate: '2026-04-10' },
        { id: 'm3', title: 'Equipment Warehouse Staging', titleAr: 'تجهيز واختبار المعدات بالمخازن', isCompleted: false, dueDate: '2026-06-04' },
        { id: 'm4', title: 'On-site Rigging & Live Audio Run', titleAr: 'التركيب الميداني والتشغيل الحي', isCompleted: false, dueDate: '2026-06-06' },
      ],
      notes: [
        { id: 'n1', author: 'System', text: 'تمت ترسية العقد من المنظم وبدء مرحلة التنفيذ التعاقدي.', timestamp: new Date().toISOString() },
      ],
      createdAt: new Date().toISOString(),
    };
    setVendorOrders((prev) => [newVendorOrder, ...prev]);

    showToast(`تهانينا! تمت ترسية العقد بنجاح برقم ${newOrderCode} وإصدار أمر التنفيذ.`, 'ok');
    return true;
  };

  const toggleOrganizerOrderMilestone = (orderId: string, milestoneId: string) => {
    setOrganizerOrders((prev) =>
      prev.map((order) => {
        if (order.id !== orderId) return order;
        const updated = order.milestones.map((m) =>
          m.id === milestoneId ? { ...m, completed: !m.completed } : m
        );
        const doneCount = updated.filter((m) => m.completed).length;
        const progress = Math.round((doneCount / updated.length) * 100);
        return {
          ...order,
          milestones: updated,
          progressPercent: progress,
          status: progress === 100 ? 'COMPLETED' : order.status,
        };
      })
    );
    showToast('تم تحديث حالة المرحلة اللوجستية بنجاح', 'ok');
  };

  const confirmOrderDeliverables = (orderId: string) => {
    if (!IS_MOCK_FALLBACK) {
      const order = organizerOrders.find((item) => item.id === orderId);
      if (!order) return;
      if (order.status !== 'COMPLETED') {
        showToast('يكتمل أمر التنفيذ بعد تسليم شركة التنفيذ، ثم يمكن اعتماد الاستلام.', 'info');
        return;
      }
      setOrganizerOrders((prev) =>
        prev.map((item) => (item.id === orderId ? { ...item, deliverablesAccepted: true } : item))
      );
      showToast('تم تأكيد استلام كافة التجهيزات وإغلاق أمر التنفيذ بنجاح!', 'ok');
      return;
    }
    setOrganizerOrders((prev) =>
      prev.map((o) =>
        o.id === orderId
          ? {
              ...o,
              deliverablesAccepted: true,
              status: 'COMPLETED',
              progressPercent: 100,
            }
          : o
      )
    );
    showToast('تم تأكيد استلام كافة التجهيزات وإغلاق أمر التنفيذ بنجاح!', 'ok');
  };

  const submitOrganizerVendorReview = (orderId: string, vendorId: string, rating: number, review: string) => {
    if (!IS_MOCK_FALLBACK) {
      const order = organizerOrders.find((item) => item.id === orderId);
      void (async () => {
        try {
          await organizerMarketplaceService.submitVendorReview(
            orderId,
            vendorId,
            order?.vendorName || '',
            rating,
            review
          );
          setOrganizerOrders((prev) =>
            prev.map((item) => (item.id === orderId ? { ...item, reviewed: true, deliverablesAccepted: true } : item))
          );
          showToast('شكراً لك! تم نشر تقييمك لشركة التنفيذ بنجاح.', 'ok');
        } catch (error) {
          showToast(getOrganizerMarketplaceErrorMessage(error, 'Failed to submit vendor review'), 'err');
        }
      })();
      return;
    }
    setOrganizerOrders((prev) =>
      prev.map((o) => (o.id === orderId ? { ...o, reviewed: true } : o))
    );
    // Two-way sync: Add to vendorReviews
    const newReviewItem: VendorReviewItem = {
      id: `rev_${Date.now()}`,
      organizerName: organizerProfile.name,
      organizerCompany: organizerProfile.organization,
      organizerAvatar: organizerProfile.avatar,
      eventTitle: 'Tech Summit Cairo 2026',
      eventTitleAr: 'قمة القاهرة للتقنية',
      rating,
      qualityRating: rating,
      punctualityRating: rating,
      communicationRating: rating,
      valueRating: rating,
      date: new Date().toISOString().split('T')[0],
      comment: review,
    };
    setVendorReviews((prev) => [newReviewItem, ...prev]);
    showToast('شكراً لك! تم نشر تقييمك لشركة التنفيذ بنجاح.', 'ok');
  };

  const publishOrganizerEvent = async (eventId: number) => {
    if (!IS_MOCK_FALLBACK && !getAccessToken()) {
      showToast('يلزم تسجيل الدخول كمنظم لنشر الفعالية.', 'err');
      go('auth');
      return;
    }

    try {
      const published = await eventsService.publishEvent(eventId);
      setOrganizerEvents((prev) =>
        prev.map((e) => (e.id === eventId ? { ...e, ...published, status: 'Published' } : e))
      );
      setEvents((prev) => {
        const exists = prev.some((e) => e.id === eventId);
        if (exists) {
          return prev.map((e) => (e.id === eventId ? { ...e, ...published, status: 'Published' } : e));
        }
        return [{ ...published, status: 'Published' }, ...prev];
      });
      showToast('تم نشر الفعالية رسمياً وفتح حجز التذاكر للجمهور!', 'ok');
    } catch (error) {
      showToast(getEventsApiErrorMessage(error, 'Failed to publish event'), 'err');
    }
  };

  const submitEventForApproval = async (
    eventData: Partial<EventItem> & Record<string, unknown>
  ): Promise<number | null> => {
    if (!IS_MOCK_FALLBACK && !getAccessToken()) {
      showToast('يلزم تسجيل الدخول كمنظم لإنشاء الفعالية.', 'err');
      go('auth');
      return null;
    }

    try {
      const submitted = await eventsService.createAndSubmitEvent({
        ...eventData,
        organizer: organizerProfile.organization,
      });

      setOrganizerEvents((prev) => {
        const without = prev.filter((e) => e.id !== submitted.id);
        return [submitted, ...without];
      });

      const adminEvent: AdminModerationEvent = {
        id: submitted.id,
        title: submitted.title,
        titleAr: submitted.titleAr || submitted.title,
        category: submitted.cat,
        categoryAr: submitted.cat,
        organizerName: organizerProfile.organization,
        organizerEmail: organizerProfile.email,
        date: submitted.date,
        time: submitted.time || '10:00',
        venue: submitted.venue,
        city: submitted.city,
        price: submitted.price,
        capacity: submitted.capacity || 500,
        submittedAt: new Date().toISOString(),
        status: 'PendingApproval',
        description: submitted.description || 'وصف الفعالية',
        descriptionAr: submitted.descriptionAr,
        coverImage: submitted.img,
        tiers: submitted.tiers || [],
        speakers: submitted.speakers || [],
        agenda: submitted.agenda || [],
        complianceCheck: {
          venueConfirmed: true,
          pricingValid: true,
          termsAccepted: true,
          aiContentClean: true,
        },
      };
      setAdminEventsQueue((prev) => [adminEvent, ...prev.filter((e) => e.id !== submitted.id)]);

      showToast('تم إرسال الفعالية للمراجعة والاعتماد من الإدارة المركزية بنجاح!', 'ok');
      return submitted.id;
    } catch (error) {
      showToast(getEventsApiErrorMessage(error, 'Failed to submit event for approval'), 'err');
      return null;
    }
  };

  const applyEventPatch = (eventId: number, patch: Partial<EventItem>) => {
    setEvents((prev) => prev.map((e) => (e.id === eventId ? { ...e, ...patch } : e)));
    setOrganizerEvents((prev) => prev.map((e) => (e.id === eventId ? { ...e, ...patch } : e)));
  };

  const updateEventTiers = (eventId: number, tiers: TicketTier[]) => {
    if (IS_MOCK_FALLBACK) {
      applyEventPatch(eventId, { tiers });
      showToast('تم تحديث فئات وأسعار التذاكر بنجاح', 'ok');
      return;
    }
    void (async () => {
      try {
        const current =
          organizerEvents.find((e) => e.id === eventId)?.tiers ||
          events.find((e) => e.id === eventId)?.tiers ||
          [];
        const nextIds = new Set(tiers.map((tier) => tier.id));
        for (const tier of current) {
          if (!nextIds.has(tier.id) && /^\d+$/.test(tier.id)) {
            await eventsService.deleteTicketType(eventId, tier.id);
          }
        }
        for (const tier of tiers) {
          if (/^\d+$/.test(tier.id)) {
            await eventsService.updateTicketType(eventId, tier.id, {
              name: tier.name,
              price: tier.price,
              capacity: tier.capacity,
            });
          } else {
            await eventsService.createTicketType(eventId, {
              name: tier.name,
              price: tier.price,
              capacity: tier.capacity,
            });
          }
        }
        await refreshOrganizerEvents(eventId);
        showToast('تم تحديث فئات وأسعار التذاكر بنجاح', 'ok');
      } catch (error) {
        showToast(getEventsApiErrorMessage(error, 'Failed to update ticket types'), 'err');
      }
    })();
  };

  const updateEventAgenda = (eventId: number, agenda: AgendaItem[]) => {
    if (IS_MOCK_FALLBACK) {
      applyEventPatch(eventId, { agenda });
      showToast('تم تحديث جدول الأعمال بنجاح', 'ok');
      return;
    }
    void (async () => {
      try {
        const currentEvent =
          organizerEvents.find((e) => e.id === eventId) || events.find((e) => e.id === eventId);
        const current = currentEvent?.agenda || [];
        const nextIds = new Set(agenda.map((item) => item.id));
        for (const item of current) {
          if (!nextIds.has(item.id) && /^\d+$/.test(item.id)) {
            await eventsService.deleteSchedule(eventId, item.id);
          }
        }
        const eventDate = currentEvent?.date || new Date().toISOString().slice(0, 10);
        for (const item of agenda) {
          const payload = agendaItemToSchedulePayload(eventDate, item);
          if (!payload) continue;
          if (/^\d+$/.test(item.id)) {
            await eventsService.updateSchedule(eventId, item.id, payload);
          } else {
            await eventsService.createSchedule(eventId, payload);
          }
        }
        await refreshOrganizerEvents(eventId);
        showToast('تم تحديث جدول الأعمال بنجاح', 'ok');
      } catch (error) {
        showToast(getEventsApiErrorMessage(error, 'Failed to update agenda'), 'err');
      }
    })();
  };

  const updateEventSpeakers = (eventId: number, speakers: Speaker[]) => {
    if (IS_MOCK_FALLBACK) {
      applyEventPatch(eventId, { speakers });
      showToast('تم تحديث قائمة المتحدثين بنجاح', 'ok');
      return;
    }
    void (async () => {
      try {
        const current =
          organizerEvents.find((e) => e.id === eventId)?.speakers ||
          events.find((e) => e.id === eventId)?.speakers ||
          [];
        const nextIds = new Set(speakers.map((speaker) => speaker.id));
        for (const speaker of current) {
          if (!nextIds.has(speaker.id) && /^\d+$/.test(speaker.id)) {
            await eventsService.unlinkSpeaker(eventId, speaker.id);
          }
        }
        for (const speaker of speakers) {
          if (/^\d+$/.test(speaker.id)) continue;
          const speakerId = await eventsService.createSpeaker({
            name: speaker.name,
            bio: speaker.bio,
            photoPath: speaker.avatar || undefined,
            linkedinUrl: speaker.linkedin,
          });
          await eventsService.linkSpeaker(eventId, speakerId);
        }
        await refreshOrganizerEvents(eventId);
        showToast('تم تحديث قائمة المتحدثين بنجاح', 'ok');
      } catch (error) {
        showToast(getEventsApiErrorMessage(error, 'Failed to update speakers'), 'err');
      }
    })();
  };

  const updateEventSponsors = (eventId: number, sponsors: Sponsor[]) => {
    if (IS_MOCK_FALLBACK) {
      applyEventPatch(eventId, { sponsors });
      showToast('تم تحديث الرعاة والشركاء بنجاح', 'ok');
      return;
    }
    void (async () => {
      try {
        const current =
          organizerEvents.find((e) => e.id === eventId)?.sponsors ||
          events.find((e) => e.id === eventId)?.sponsors ||
          [];
        const nextIds = new Set(sponsors.map((sponsor) => sponsor.id));
        for (const sponsor of current) {
          if (!nextIds.has(sponsor.id) && /^\d+$/.test(sponsor.id)) {
            await eventsService.deleteSponsor(eventId, sponsor.id);
          }
        }
        for (const sponsor of sponsors) {
          if (/^\d+$/.test(sponsor.id)) continue;
          await eventsService.createSponsor(eventId, {
            name: sponsor.name,
            logoPath: sponsor.logo || undefined,
            tier: sponsor.tier,
          });
        }
        await refreshOrganizerEvents(eventId);
        showToast('تم تحديث الرعاة والشركاء بنجاح', 'ok');
      } catch (error) {
        showToast(getEventsApiErrorMessage(error, 'Failed to update sponsors'), 'err');
      }
    })();
  };

  const markAllNotificationsRead = () => {
    if (!IS_MOCK_FALLBACK) {
      void accountService
        .markAllNotificationsRead()
        .then(() => {
          setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
          showToast('All notifications marked as read', 'info');
        })
        .catch((error) => {
          showToast(getAccountApiErrorMessage(error, 'Failed to mark notifications as read'), 'err');
        });
      return;
    }
    setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
    showToast('All notifications marked as read', 'info');
  };

  const resetDemoData = () => {
    localStorage.removeItem('eviq-auth');
    localStorage.removeItem('eviq-user-profile');
    setCurrentUser(DEFAULT_ATTENDEE_USER);
    setEvents(IS_MOCK_FALLBACK ? INITIAL_EVENTS : []);
    setOrganizerEvents(IS_MOCK_FALLBACK ? INITIAL_EVENTS : []);
    setOrganizerProfile(DEFAULT_ORGANIZER_PROFILE);
    setFavs(IS_MOCK_FALLBACK ? [1, 2] : []);
    sessionStorage.removeItem('eviq-screen');
    go('landing');
    showToast('Demo data reset to initial state', 'info');
  };

  return (
    <AppContext.Provider
      value={{
        screen,
        screenParams,
        role,
        currentUser,
        isAuthenticated,
        events,
        favs,
        bookings,
        tickets,
        notifications,
        toast,
        dismissToast,
        isLoading,
        setIsLoading,
        toggleLoading,
        go,
        setRole,
        setCurrentUser,
        updateUserProfile,
        changePassword,
        cancelBooking,
        loadTicketQr,
        organizerBookings,
        exportOrganizerBookings,
        eventCategories,
        vendorDashboard,
        login,
        logout,
        toggleFav,
        bookTickets,
        bookMultiTickets,
        payBooking,
        showToast,
        markAllNotificationsRead,
        resetDemoData,

        // Admin Domain Exports
        activeAdminTab,
        setActiveAdminTab,
        selectedAdminUserId,
        setSelectedAdminUserId,
        selectedAdminKycId,
        setSelectedAdminKycId,
        selectedAdminEventId,
        setSelectedAdminEventId,
        adminUsers,
        adminKycQueue,
        adminEventsQueue,
        adminCategories,
        adminDisputes,
        adminBroadcasts,
        adminMetrics,
        adminOverview,
        refreshAdminHealth,
        adminSettings,
        addAdminUser,
        refreshAdminUsers,
        toggleUserStatus,
        reviewKyc,
        moderateEvent,
        addCategory,
        toggleCategoryActive,
        updateDisputeStatus,
        sendBroadcast,
        updateAdminSettings,

        // Vendor Domain Exports
        activeVendorTab,
        setActiveVendorTab,
        vendorProfile,
        updateVendorProfile,
        vendorServices,
        addVendorService,
        updateVendorService,
        deleteVendorService,
        toggleVendorServiceActive,
        vendorRfqs,
        selectedVendorRfqId,
        setSelectedVendorRfqId,
        vendorQuotations,
        selectedQuotationId,
        setSelectedQuotationId,
        submitQuotation,
        withdrawQuotation,
        vendorOrders,
        selectedVendorOrderId,
        setSelectedVendorOrderId,
        updateServiceOrderStatus,
        toggleOrderMilestone,
        addOrderNote,
        vendorReviews,
        replyToVendorReview,
        vendorPayoutSettings,
        updateVendorPayoutSettings,
        setVendorKycStatus,
        submitVendorKyc,
        openVendorKycDocument,

        // Organizer Domain Exports (O01 - O25)
        activeOrganizerTab,
        setActiveOrganizerTab,
        organizerProfile,
        updateOrganizerProfile,
        gateScans,
        gateOpen,
        toggleGate,
        verifyGateTicket,
        organizerRfqs,
        createOrganizerRFQ,
        organizerQuotes,
        awardQuotationContract,
        organizerOrders,
        organizerMarketplaceVendors,
        toggleOrganizerOrderMilestone,
        confirmOrderDeliverables,
        submitOrganizerVendorReview,
        selectedCommandCenterEventId,
        setSelectedCommandCenterEventId,
        organizerEvents,
        refreshOrganizerEvents,
        publishOrganizerEvent,
        submitEventForApproval,
        updateEventTiers,
        updateEventAgenda,
        updateEventSpeakers,
        updateEventSponsors,
      }}
    >
      {children}
    </AppContext.Provider>
  );
};

export const useApp = () => {
  const context = useContext(AppContext);
  if (!context) {
    throw new Error('useApp must be used within an AppProvider');
  }
  return context;
};
