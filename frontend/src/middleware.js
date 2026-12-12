
import { NextResponse } from "next/server";

const ROLE_ROUTES = [
  { prefix: "/admin", role: "ADMIN" },
  { prefix: "/manager", role: "MANAGER" },
  { prefix: "/doctor", role: "DOCTOR" },
  { prefix: "/cashier", role: "CASHIER" },
  { prefix: "/pharmacy", role: "PHARMACY" },
  { prefix: "/patient", role: "CUSTOMER" },
];

const LOGIN_ROUTES = {
  ADMIN: "/admin/login",
  MANAGER: "/manager/login",
  DOCTOR: "/doctor/login",
  CASHIER: "/cashier/login",
  PHARMACY: "/pharmacy/login",
  CUSTOMER: "/patient/login",
};

const PUBLIC_PATHS = new Set([
  "/login",
  "/register",
  "/patient/login",
  "/patient/register",
  "/admin/login",
  "/manager/login",
  "/doctor/login",
  "/cashier/login",
  "/pharmacy/login",
  "/forbidden",
]);

function normalizePath(path) {
  return path.length > 1
    ? path.replace(/\/+$/, "")
    : path;
}

function getRouteRule(pathname) {
  return ROLE_ROUTES.find(
    ({ prefix }) =>
      pathname === prefix ||
      pathname.startsWith(`${prefix}/`)
  );
}

function redirectToLogin(request, role, reason = "session-expired") {
  const loginPath = LOGIN_ROUTES[role] || "/login";
  const url = new URL(loginPath, request.url);

  url.searchParams.set("reason", reason);
  url.searchParams.set(
    "next",
    request.nextUrl.pathname + request.nextUrl.search
  );

  return NextResponse.redirect(url);
}

async function verifySession(request, cookieName, token) {
  const backendUrl = process.env.BACKEND_API_URL;

  if (backendUrl) {
    const baseUrl = backendUrl.replace(/\/+$/, "");

    return fetch(`${baseUrl}/api/auth/me`, {
      method: "GET",
      headers: {
        Cookie: `${cookieName}=${token}`,
        Accept: "application/json",
      },
      cache: "no-store",
      signal: AbortSignal.timeout(10000),
    });
  }

  // Keep local development working when the backend URL is not configured.
  return fetch(new URL("/api/auth/me", request.url), {
    method: "GET",
    headers: {
      Cookie: `${cookieName}=${token}`,
      Accept: "application/json",
    },
    cache: "no-store",
    signal: AbortSignal.timeout(10000),
  });
}

function redirectToForbidden(request) {
  return NextResponse.redirect(
    new URL("/forbidden", request.url)
  );
}

export async function middleware(request) {
  const pathname = normalizePath(request.nextUrl.pathname);

  if (PUBLIC_PATHS.has(pathname)) {
    return NextResponse.next();
  }

  const rule = getRouteRule(pathname);

  if (!rule) {
    return NextResponse.next();
  }

  const cookieName =
    process.env.AUTH_COOKIE_NAME || "medichannel_token";

  const token = request.cookies.get(cookieName)?.value;

  if (!token) {
    return redirectToLogin(request, rule.role);
  }

  try {
    const sessionResponse = await verifySession(
      request,
      cookieName,
      token
    );

    if (sessionResponse.status === 401) {
      return redirectToLogin(request, rule.role);
    }

    if (sessionResponse.status === 403) {
      return redirectToForbidden(request);
    }

    if (!sessionResponse.ok) {
      return redirectToLogin(
        request,
        rule.role,
        "auth-unavailable"
      );
    }

    const user = await sessionResponse.json();

    if (!user?.id || !user?.role) {
      return redirectToLogin(request, rule.role);
    }

    // A user can only access their own role area.
    if (user.role !== rule.role) {
      return redirectToForbidden(request);
    }

    const response = NextResponse.next();

    response.headers.set(
      "Cache-Control",
      "private, no-store"
    );

    return response;
  } catch {
    return redirectToLogin(
      request,
      rule.role,
      "auth-unavailable"
    );
  }
}

export const config = {
  matcher: [
    "/admin/:path*",
    "/manager/:path*",
    "/doctor/:path*",
    "/cashier/:path*",
    "/pharmacy/:path*",
    "/patient/:path*",
  ],
};
