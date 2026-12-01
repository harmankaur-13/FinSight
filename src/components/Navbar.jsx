import { useState, useEffect, useRef } from 'react';
import { Link, NavLink, useNavigate, useLocation } from 'react-router-dom';
import SettingsButton from './SettingsButton';
import { getRoleDashboardPath } from '../hooks/useFinanceData';

export default function Navbar({ user, onLogout }) {
  const navigate = useNavigate();
  const location = useLocation();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const headerRef = useRef(null);
  const isAuth = Boolean(user?.isLoggedIn && !user?.needsOnboarding);
  const role = user?.userType || 'student';
  const dashPath = getRoleDashboardPath(role);

  useEffect(() => {
    setMobileMenuOpen(false);
  }, [location.pathname]);

  useEffect(() => {
    if (!mobileMenuOpen) return;
    const handleOutside = (e) => {
      if (headerRef.current && !headerRef.current.contains(e.target)) {
        setMobileMenuOpen(false);
      }
    };
    const handleKeyDown = (e) => {
      if (e.key === 'Escape') {
        setMobileMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('touchstart', handleOutside);
    document.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('touchstart', handleOutside);
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, [mobileMenuOpen]);

  const handleMobileNavigate = (path) => {
    setMobileMenuOpen(false);
    navigate(path);
  };

  return (
    <header className="navbar-wrapper" ref={headerRef}>
      <div className="navbar">
        <div className="nav-left">
          <Link to={isAuth ? dashPath : "/"} className="logo">
            <span>F</span> FinSight
          </Link>
        </div>

        <nav className="nav-center">
          {!isAuth && (
            <NavLink to="/" end className={({ isActive }) => (isActive ? 'active' : '')}>
              Home
            </NavLink>
          )}
          {isAuth && (
            <NavLink to={dashPath} className={({ isActive }) => (isActive ? 'active' : '')}>
              Dashboard
            </NavLink>
          )}
          <NavLink to="/features" className={({ isActive }) => (isActive ? 'active' : '')}>
            Features
          </NavLink>
          <NavLink to="/news" className={({ isActive }) => (isActive ? 'active' : '')}>
            News
          </NavLink>
          <NavLink
            to="/stocks"
            className={({ isActive }) => (isActive || location.pathname === '/markets' || location.pathname === '/ratings' ? 'active' : '')}
          >
            Stocks
          </NavLink>
          <NavLink to="/about" className={({ isActive }) => (isActive ? 'active' : '')}>
            About
          </NavLink>
        </nav>

        <div className="nav-actions">
          <SettingsButton user={user} onLogout={onLogout} />
          {isAuth ? (
            <>
              <button
                className="btn btn-ghost"
                onClick={() => navigate(dashPath)}
              >
                Dashboard
              </button>
              <button
                className="btn btn-outline"
                onClick={() => {
                  if (onLogout) onLogout();
                  navigate('/login');
                }}
              >
                Log out
              </button>
            </>
          ) : (
            <>
              <button 
                className="btn btn-ghost" 
                id="navLoginBtn"
                onClick={() => navigate('/login')}
              >
                Log in
              </button>
              <button 
                className="btn btn-primary" 
                id="navSignupBtn"
                onClick={() => navigate('/signup')}
              >
                Get Started
              </button>
            </>
          )}
          <button
            type="button"
            className="mobile-menu-toggle"
            aria-label={mobileMenuOpen ? 'Close navigation menu' : 'Open navigation menu'}
            aria-expanded={mobileMenuOpen}
            onClick={() => setMobileMenuOpen((prev) => !prev)}
          >
            {mobileMenuOpen ? (
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <line x1="18" y1="6" x2="6" y2="18" />
                <line x1="6" y1="6" x2="18" y2="18" />
              </svg>
            ) : (
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <line x1="3" y1="6" x2="21" y2="6" />
                <line x1="3" y1="12" x2="21" y2="12" />
                <line x1="3" y1="18" x2="21" y2="18" />
              </svg>
            )}
          </button>
        </div>
      </div>

      {mobileMenuOpen && (
        <div className="mobile-nav-drawer" role="dialog" aria-label="Mobile navigation">
          <nav className="mobile-nav-links">
            {!isAuth && (
              <NavLink to="/" end className={({ isActive }) => (isActive ? 'active' : '')}>
                Home
              </NavLink>
            )}
            {isAuth && (
              <NavLink to={dashPath} className={({ isActive }) => (isActive ? 'active' : '')}>
                Dashboard
              </NavLink>
            )}
            <NavLink to="/features" className={({ isActive }) => (isActive ? 'active' : '')}>
              Features
            </NavLink>
            <NavLink to="/news" className={({ isActive }) => (isActive ? 'active' : '')}>
              News
            </NavLink>
            <NavLink
              to="/stocks"
              className={({ isActive }) => (isActive || location.pathname === '/markets' || location.pathname === '/ratings' ? 'active' : '')}
            >
              Stocks
            </NavLink>
            <NavLink to="/about" className={({ isActive }) => (isActive ? 'active' : '')}>
              About
            </NavLink>
          </nav>

          <div className="mobile-nav-actions">
            {isAuth ? (
              <>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => handleMobileNavigate(dashPath)}
                >
                  Dashboard
                </button>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => {
                    setMobileMenuOpen(false);
                    if (onLogout) onLogout();
                    navigate('/login');
                  }}
                >
                  Log out
                </button>
              </>
            ) : (
              <>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => handleMobileNavigate('/login')}
                >
                  Log in
                </button>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => handleMobileNavigate('/signup')}
                >
                  Get Started
                </button>
              </>
            )}
          </div>
        </div>
      )}
    </header>
  );
}
