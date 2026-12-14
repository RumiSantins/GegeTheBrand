import React, { useEffect, lazy, Suspense } from 'react';
import { BrowserRouter as Router, Routes, Route, useLocation, Navigate } from 'react-router-dom';
import Lenis from 'lenis';
import { CartProvider } from './context/CartContext';
import { AuthProvider } from './context/AuthContext';
import { WishlistProvider } from './context/WishlistContext';
import { ThemeProvider } from './context/ThemeContext';
import Header from './components/Header/Header';
import Footer from './components/Footer/Footer';
import CartDrawer from './components/Cart/CartDrawer';
import Home from './pages/Home';
import WhatsAppBubble from './components/WhatsAppBubble/WhatsAppBubble';

const ProductDetail = lazy(() => import('./pages/ProductDetail'));
const AdminLogin = lazy(() => import('./components/Admin/AdminLogin'));
const AdminDashboard = lazy(() => import('./components/Admin/AdminDashboard'));
const OrderReceipt = lazy(() => import('./components/Admin/OrderReceipt'));
const EmployeeLogin = lazy(() => import('./components/Admin/EmployeeLogin'));
const EmployeeRegister = lazy(() => import('./components/Admin/EmployeeRegister'));
const EmployeeDashboard = lazy(() => import('./components/Admin/EmployeeDashboard'));
const Wishlist = lazy(() => import('./pages/Wishlist'));
const SharedWishlist = lazy(() => import('./pages/SharedWishlist'));
const Links = lazy(() => import('./pages/Links'));
const Nosotros = lazy(() => import('./pages/Nosotros'));
const Sale = lazy(() => import('./pages/Sale'));

const PageLoader = () => (
  <div className="min-h-[60vh] flex items-center justify-center bg-secondary dark:bg-[#07020f]">
    <div className="w-8 h-8 border-2 border-gray-300 dark:border-gray-700 border-t-black dark:border-t-white rounded-full animate-spin" />
  </div>
);

const AppContent = () => {
  const location = useLocation();
  const isAdminRoute = location.pathname.startsWith('/admin') || location.pathname.startsWith('/employee');
  const isLinksRoute = location.pathname === '/links';
  const isIsolatedRoute = isAdminRoute || isLinksRoute;

  useEffect(() => {
    // Initialize Lenis for buttery smooth scrolling
    const lenis = new Lenis({
      duration: 1.2,
      easing: (t) => Math.min(1, 1.001 - Math.pow(2, -10 * t)), // https://www.desmos.com/calculator/brs54l4xou
      direction: 'vertical',
      gestureDirection: 'vertical',
      smooth: true,
      mouseMultiplier: 1,
      smoothTouch: false,
      touchMultiplier: 2,
      infinite: false,
    });

    function raf(time) {
      lenis.raf(time);
      requestAnimationFrame(raf);
    }

    requestAnimationFrame(raf);

    // Make lenis globally available so Header.jsx can use lenis.scrollTo
    window.lenis = lenis;

    return () => {
      lenis.destroy();
      window.lenis = null;
    };
  }, []);

  // Handle cross-page hash navigation and scroll-to-top
  useEffect(() => {
    // If we are on the homepage
    if (location.pathname === '/') {
      if (location.hash) {
        // Scroll to specific section
        const scrollToElement = (retryCount = 0) => {
          const id = location.hash.replace('#', '');
          const el = document.getElementById(id);
          
          if (el) {
            // Give extra frame for layout to settle
            requestAnimationFrame(() => {
              if (window.lenis) {
                // Landing at -140 looks cleaner with the fixed header and section padding
                window.lenis.scrollTo(el, { offset: -140, duration: 1.5 });
              } else {
                const headerOffset = 140;
                const elementPosition = el.getBoundingClientRect().top;
                const offsetPosition = elementPosition + window.pageYOffset - headerOffset;
                window.scrollTo({ top: offsetPosition, behavior: 'smooth' });
              }
            });
          } else if (retryCount < 10) {
            // Be more persistent (up to 1 second)
            setTimeout(() => scrollToElement(retryCount + 1), 100);
          }
        };

        // Start checking after a small initial delay
        setTimeout(() => scrollToElement(0), 100);
      } else {
        // Scroll to top of homepage when no hash
        if (window.lenis) {
          window.lenis.scrollTo(0, { duration: 1.2 });
        } else {
          window.scrollTo({ top: 0, behavior: 'smooth' });
        }
      }
    }
  }, [location.pathname, location.hash]);

  return (
    <div className={`flex flex-col min-h-screen font-body transition-colors duration-500 ${!isIsolatedRoute ? 'bg-secondary dark:bg-[#07020f] text-primary dark:text-gray-100' : (isAdminRoute ? 'bg-gray-50 text-primary' : '')}`}>
      {!isIsolatedRoute && <Header />}
      {!isIsolatedRoute && <CartDrawer />}
      <main className="flex-grow">
        <Suspense fallback={<PageLoader />}>
          <Routes>
            <Route path="/" element={<Home />} />
            <Route path="/product/:id" element={<ProductDetail />} />
            <Route path="/admin" element={<Navigate to="/admin/login" replace />} />
            <Route path="/admin/login" element={<AdminLogin />} />
            <Route path="/admin/dashboard" element={<AdminDashboard />} />
            <Route path="/admin/receipt/:id" element={<OrderReceipt />} />
            <Route path="/employee" element={<Navigate to="/employee/login" replace />} />
            <Route path="/employee/login" element={<EmployeeLogin />} />
            <Route path="/employee/register" element={<EmployeeRegister />} />
            <Route path="/employee/dashboard" element={<EmployeeDashboard />} />
            <Route path="/wishlist" element={<Wishlist />} />
            <Route path="/wishlist/shared" element={<SharedWishlist />} />
            <Route path="/links" element={<Links />} />
            <Route path="/nosotros" element={<Nosotros />} />
            <Route path="/sale" element={<Sale />} />
          </Routes>
        </Suspense>
      </main>
      {!isIsolatedRoute && <Footer />}
      {!isIsolatedRoute && <WhatsAppBubble />}
    </div>
  );
};

function App() {
  return (
    <ThemeProvider>
      <AuthProvider>
        <WishlistProvider>
          <CartProvider>
            <Router>
              <AppContent />
            </Router>
          </CartProvider>
        </WishlistProvider>
      </AuthProvider>
    </ThemeProvider>
  );
}

export default App;
