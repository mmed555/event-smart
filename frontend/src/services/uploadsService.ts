import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';

export const uploadsService = {
  async uploadImage(file: File): Promise<string> {
    if (IS_MOCK_FALLBACK) {
      return URL.createObjectURL(file);
    }
    const formData = new FormData();
    formData.append('file', file);
    const response = await apiClient.post<ApiResponse<{ url: string; path: string }>>(
      '/uploads/images',
      formData,
      {
        headers: {
          'Content-Type': 'multipart/form-data',
        },
      }
    );
    if (response.data.success && response.data.data?.url) {
      return response.data.data.url;
    }
    throw new Error(response.data.error?.message || 'Failed to upload image');
  },
};

export default uploadsService;
