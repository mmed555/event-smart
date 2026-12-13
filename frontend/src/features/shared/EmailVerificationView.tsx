import React, { useState, useEffect } from 'react';
import { useNavigate, useSearchParams, Link } from 'react-router-dom';
import { useApp } from '../../context/AppContext';
import { authService, getApiErrorMessage } from '../../services/authService';
import { useI18n } from '../../i18n';
import { AuthCardSkeleton } from '../../components/ui/skeleton';
import { MailCheck, RefreshCw, ArrowLeft, ArrowRight, Sparkles, CheckCircle2 } from 'lucide-react';

export const EmailVerificationView: React.FC = () => {
  const { isLoading: isSkeletonPreview, showToast } = useApp();
  const { language } = useI18n();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const isAr = language === 'ar';

  const emailParam = searchParams.get('email') || '';
  const tokenParam = searchParams.get('token') || '';
  const purpose = searchParams.get('purpose') || 'verify';

  const [token, setToken] = useState(tokenParam);
  const [verifyError, setVerifyError] = useState<string | null>(null);
  const [timer, setTimer] = useState<number>(60);
  const [canResend, setCanResend] = useState<boolean>(false);
  const [isVerifying, setIsVerifying] = useState<boolean>(false);
  const [isSuccess, setIsSuccess] = useState<boolean>(false);

  useEffect(() => {
    if (timer > 0) {
      const interval = setInterval(() => setTimer((t) => t - 1), 1000);
      return () => clearInterval(interval);
    } else {
      setCanResend(true);
    }
  }, [timer]);

  if (isSkeletonPreview) {
    return <AuthCardSkeleton />;
  }

  const handleResend = () => {
    showToast(
      isAr
        ? 'إعادة إرسال رمز التفعيل غير متاحة من الواجهة. استخدم الرمز المرسل إلى بريدك.'
        : 'Resending the verification token is not available here. Use the token sent to your email.',
      'info'
    );
  };

  const handleVerify = async () => {
    const code = token.trim();
    if (!code) return;

    setIsVerifying(true);
    setVerifyError(null);
    try {
      await authService.verifyEmailOtp(code);
      setIsSuccess(true);
      showToast(isAr ? 'تم التحقق من الحساب بنجاح!' : 'Verification successful!', 'ok');
      setTimeout(() => {
        if (purpose === 'reset') {
          navigate(`/reset-password?token=${encodeURIComponent(code)}`);
        } else {
          navigate('/auth');
        }
      }, 1200);
    } catch (error) {
      setVerifyError(getApiErrorMessage(error, isAr ? 'رمز التحقق غير صالح' : 'Verification token is invalid'));
    } finally {
      setIsVerifying(false);
    }
  };

  return (
    <div className="flex min-h-[calc(100vh-80px)] items-center justify-center px-4 py-12 bg-linear-to-b from-slate-50 to-slate-100/70">
      <div className="w-full max-w-md rounded-3xl bg-white p-8 sm:p-10 shadow-soft border border-slate-200">
        <div className="mx-auto flex size-14 items-center justify-center rounded-2xl bg-emerald-50 text-emerald-600 shadow-xs">
          <MailCheck className="size-7" />
        </div>

        <div className="mt-5 text-center">
          <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-bold text-emerald-600">
            <Sparkles className="size-3" />
            <span>S05 · {isAr ? 'تفعيل البريد الإلكتروني' : 'Email OTP Verification'}</span>
          </span>
          <h1 className="mt-2 text-2xl font-black text-slate-900 tracking-tight">
            {isAr ? 'تحقق من بريدك الإلكتروني' : 'Verify Your Email'}
          </h1>
          <p className="mt-2 text-xs text-slate-500 leading-relaxed">
            {isAr ? 'أدخل رمز التفعيل المرسل إلى' : 'Enter the verification token sent to'}
          </p>
          <p className="mt-1 text-xs font-bold text-slate-800 font-mono" dir="ltr">
            {emailParam}
          </p>
        </div>

        {!isSuccess ? (
          <div className="mt-8 space-y-6">
            <input
              type="text"
              value={token}
              onChange={(e) => setToken(e.target.value)}
              placeholder={isAr ? 'رمز التفعيل' : 'Verification token'}
              className="w-full rounded-xl border border-slate-200 bg-slate-50/50 px-4 py-2.5 text-xs font-mono text-slate-800 focus:bg-white focus:border-emerald-500 focus:outline-hidden"
              dir="ltr"
              autoFocus
            />
            {verifyError && <p className="text-[11px] font-medium text-red-600">{verifyError}</p>}

            <button
              onClick={() => void handleVerify()}
              disabled={isVerifying || token.trim().length < 6}
              className="w-full flex items-center justify-center gap-2 rounded-xl bg-emerald-600 px-4 py-3 text-xs font-bold text-white shadow-soft hover:bg-emerald-700 active:scale-[0.99] transition disabled:opacity-50"
            >
              {isVerifying ? (
                <div className="size-4 animate-spin rounded-full border-2 border-white border-t-transparent" />
              ) : (
                <>
                  <span>{isAr ? 'تأكيد الرمز وتفعيل الحساب' : 'Verify & Continue'}</span>
                  {isAr ? <ArrowLeft className="size-4" /> : <ArrowRight className="size-4" />}
                </>
              )}
            </button>

            {/* Resend Timer */}
            <div className="text-center pt-2">
              {canResend ? (
                <button
                  onClick={handleResend}
                  className="inline-flex items-center gap-1.5 text-xs font-bold text-emerald-600 hover:text-emerald-700 transition"
                >
                  <RefreshCw className="size-3.5" />
                  <span>{isAr ? 'إعادة إرسال الرمز الآن' : 'Resend Code Now'}</span>
                </button>
              ) : (
                <p className="text-xs text-slate-400">
                  {isAr ? 'إعادة الإرسال متاحة بعد' : 'Resend code available in'}{' '}
                  <span className="font-bold text-slate-600 font-mono">00:{timer < 10 ? `0${timer}` : timer}</span>
                </p>
              )}
            </div>
          </div>
        ) : (
          <div className="mt-8 space-y-4 text-center">
            <div className="mx-auto flex size-14 items-center justify-center rounded-full bg-emerald-100 text-emerald-600 animate-bounce">
              <CheckCircle2 className="size-8" />
            </div>
            <p className="text-sm font-bold text-slate-900">
              {isAr ? 'تم التحقق بنجاح! جاري تحويلك...' : 'Verified Successfully! Redirecting...'}
            </p>
          </div>
        )}

        <div className="mt-6 pt-6 border-t border-slate-100 text-center">
          <Link
            to="/auth"
            className="inline-flex items-center gap-1.5 text-xs font-bold text-slate-600 hover:text-emerald-600 transition"
          >
            {isAr ? <ArrowRight className="size-3.5" /> : <ArrowLeft className="size-3.5" />}
            <span>{isAr ? 'العودة لتسجيل الدخول' : 'Back to Sign In'}</span>
          </Link>
        </div>
      </div>
    </div>
  );
};
