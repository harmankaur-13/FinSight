import { useState, useEffect, useRef } from 'react';
import { Link, NavLink, useNavigate, useLocation } from 'react-router-dom';
import { getRoleDashboardPath } from '../hooks/useFinanceData';
import FloatingSettings from './FloatingSettings';

export default function DashboardNav({ user, onLogout, onSwitchRole }) {
  const navigate = useNavigate();
  const location = useLocation();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const wrapperRef = useRef(null);
  const role = user?.userType || 'student';

  const getDashboardRoute = () => getRoleDashboardPath(role);

  const roleTitle = role === 'tech' ? 'Large / Tech Enterprise' : role === 'business' ? 'Business Intelligence' : 'Student Learner';

  useEffect(() => {
    setMobileMenuOpen(false);
  }, [location.pathname]);

  useEffect(() => {
    if (!mobileMenuOpen) return;
    const handleOutside = (e) => {
      if (wrapperRef.current && !wrapperRef.current.contains(e.target)) {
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

  const handleRoleSwitch = (nextRole, path) => {
    setMobileMenuOpen(false);
    if (onSwitchRole) onSwitchRole(nextRole);
    navigate(path);
  };

  return (
    <div className="dashboard-nav-wrapper" ref={wrapperRef}>
      <div className="dashboard-nav">
        <div className="dash-nav-left">
          <Link to={getDashboardRoute()} className="logo">
            <span>F</span> FinSight
          </Link>
          
          <span className="role-badge">{roleTitle}</span>
        </div>

        <nav className="dash-nav-links">
          <NavLink 
            to={getDashboardRoute()} 
            className={({ isActive }) => (isActive ? 'active' : '')}
          >
            Dashboard
          </NavLink>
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

        <div className="dash-nav-right">
          {user?.isDemo && (
            <div className="demo-switcher" title="Preview different dashboard roles in Demo mode">
              <span>Demo View:</span>
              <button 
                type="button"
                className={role === 'student' ? 'active' : ''} 
                onClick={() => handleRoleSwitch('student', '/student-dashboard')}
              >
                Student
              </button>
              <button 
                type="button"
                className={role === 'business' ? 'active' : ''} 
                onClick={() => handleRoleSwitch('business', '/business-dashboard')}
              >
                Business
              </button>
              <button 
                type="button"
                className={role === 'tech' ? 'active' : ''} 
                onClick={() => handleRoleSwitch('tech', '/tech-dashboard')}
              >
                Big Tech
              </button>
            </div>
          )}

          <FloatingSettings user={user} onLogout={onLogout} />

          <button 
            className="btn btn-outline btn-small dash-logout-btn"
            onClick={() => {
              if (onLogout) onLogout();
              navigate('/login');
            }}
          >
            Logout
          </button>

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
        <div className="mobile-nav-drawer" role="dialog" aria-label="Dashboard mobile navigation">
          <div className="mobile-drawer-meta">
            <span className="role-badge">{roleTitle}</span>
          </div>

          <nav className="mobile-nav-links">
            <NavLink
              to={getDashboardRoute()}
              className={({ isActive }) => (isActive ? 'active' : '')}
            >
              Dashboard
            </NavLink>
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

          {user?.isDemo && (
            <div className="mobile-demo-switcher">
              <span className="mobile-demo-label">Demo View</span>
              <div className="mobile-demo-buttons">
                <button
                  type="button"
                  className={role === 'student' ? 'active' : ''}
                  onClick={() => handleRoleSwitch('student', '/student-dashboard')}
                >
                  Student
                </button>
                <button
                  type="button"
                  className={role === 'business' ? 'active' : ''}
                  onClick={() => handleRoleSwitch('business', '/business-dashboard')}
                >
                  Business
                </button>
                <button
                  type="button"
                  className={role === 'tech' ? 'active' : ''}
                  onClick={() => handleRoleSwitch('tech', '/tech-dashboard')}
                >
                  Big Tech
                </button>
              </div>
            </div>
          )}

          <div className="mobile-nav-actions">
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
          </div>
        </div>
      )}
    </div>
  );
}
