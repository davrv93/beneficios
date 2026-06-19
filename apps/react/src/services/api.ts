import axios from 'axios';

const API_URL = import.meta.env.VITE_API_URL || '/api';

export const api = axios.create({
  baseURL: API_URL,
  headers: { 'Content-Type': 'application/json' },
});

api.interceptors.request.use((config) => {
  const token = localStorage.getItem('fidelidad_access_token');
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

let refrescando = false;
let colaPendiente: Array<() => void> = [];

api.interceptors.response.use(
  (response) => response,
  async (error) => {
    const original = error.config;

    if (error.response?.status === 401 && !original._retry) {
      original._retry = true;

      const refreshToken = localStorage.getItem('fidelidad_refresh_token');
      if (!refreshToken) {
        limpiarSesion();
        return Promise.reject(error);
      }

      if (refrescando) {
        return new Promise((resolve) => {
          colaPendiente.push(() => resolve(api(original)));
        });
      }

      refrescando = true;
      try {
        const { data } = await axios.post(`${API_URL}/auth/refresh`, { refresh_token: refreshToken });
        localStorage.setItem('fidelidad_access_token', data.access_token);
        localStorage.setItem('fidelidad_refresh_token', data.refresh_token);
        colaPendiente.forEach((cb) => cb());
        colaPendiente = [];
        refrescando = false;
        return api(original);
      } catch (refreshError) {
        refrescando = false;
        limpiarSesion();
        return Promise.reject(refreshError);
      }
    }

    return Promise.reject(error);
  }
);

function limpiarSesion() {
  localStorage.removeItem('fidelidad_access_token');
  localStorage.removeItem('fidelidad_refresh_token');
  window.location.href = '/login';
}

export default api;
