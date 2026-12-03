import React from 'react';
import ReactDOM from 'react-dom/client';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import App from './App.tsx';
import { ErrorBoundary } from './components/ErrorBoundary.tsx';
import './index.css';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      refetchOnWindowFocus: false,
      retry: 2,
      staleTime: 1000 * 30, // 30 seconds
    },
  },
});

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <ErrorBoundary>
      <QueryClientProvider client={queryClient}>
        <App />
      </QueryClientProvider>
    </ErrorBoundary>
  </React.StrictMode>,
);

// Signal to the startup splash controller that React is mounted underneath
if (typeof window !== 'undefined' && (window as any).__onDikhanAppMounted) {
  (window as any).__onDikhanAppMounted();
} else if (typeof window !== 'undefined' && (window as any).__dismissDikhanSplash) {
  (window as any).__dismissDikhanSplash();
}
