class AuthSessionState {
  bool isAuthenticated;

  AuthSessionState({required this.isAuthenticated});

  void markAuthenticated() {
    isAuthenticated = true;
  }

  void markLoggedOut() {
    isAuthenticated = false;
  }
}
