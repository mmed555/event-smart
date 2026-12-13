import { apiClient, ApiResponse } from './apiClient';

export interface VendorDashboardSnapshot {
  winRate: number;
  activeOrders: number;
  completedRevenue: number;
  ratingAverage: number | null;
  reviewsCount: number;
  matchingOpenRfqs: number;
  completedOrders: number;
}

export async function getVendorDashboard(): Promise<VendorDashboardSnapshot> {
  const response = await apiClient.get<ApiResponse<Record<string, unknown>>>('/vendor/dashboard');
  const data = response.data.data || {};
  const ordersByStatus = (data.serviceOrdersByStatus || {}) as Record<string, number>;
  const completedOrders = Number(ordersByStatus.COMPLETED ?? ordersByStatus.completed ?? 0);
  return {
    winRate: Number(data.winRate ?? 0),
    activeOrders: Number(data.activeOrders ?? 0),
    completedRevenue: Number(data.completedRevenue ?? 0),
    ratingAverage: data.ratingAverage == null ? null : Number(data.ratingAverage),
    reviewsCount: Number(data.reviewsCount ?? 0),
    matchingOpenRfqs: Number(data.matchingOpenRfqs ?? 0),
    completedOrders,
  };
}
