import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Text controllers to read the input from the fields
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Get the FirebaseAuth instance
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // State variables
  bool _isLogin = true; // Toggle between Login and Sign Up
  bool _isLoading = false; // Show loading indicator
  String? _errorMessage; // Show error messages

  // --- Main Authentication Function ---
  Future<void> _submitForm() async {
    // Basic validation
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() {
        _errorMessage = "Please enter both email and password.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null; // Clear old errors
    });

    try {
      if (_isLogin) {
        // --- User is trying to LOG IN ---
        await _auth.signInWithEmailAndPassword(
          email: _emailController.text.trim(), // Use .trim()
          password: _passwordController.text.trim(), // Use .trim()
        );
      } else {
        // --- User is trying to SIGN UP ---
        await _auth.createUserWithEmailAndPassword(
          email: _emailController.text.trim(), // Use .trim()
          password: _passwordController.text.trim(), // Use .trim()
        );
      }
      // If successful, the AuthWrapper (in auth_wrapper.dart)
      // will automatically navigate to the HomeScreen.

    } on FirebaseAuthException catch (e) {
      // Handle Firebase-specific errors
      setState(() {
        _errorMessage = e.message; // e.g., "User not found", "Wrong password"
      });
    } catch (e) {
      // Handle other unexpected errors
      setState(() {
        _errorMessage = "An unknown error occurred. Please try again.";
      });
    }

    // Hide loading indicator if the widget is still on screen
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // --- Toggle between Login and Sign Up ---
  void _toggleFormMode() {
    setState(() {
      _isLogin = !_isLogin;
      _errorMessage = null; // Clear errors when toggling
    });
  }


  @override
  void dispose() {
    // Clean up the controllers when the widget is removed
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            // Ensures the UI is scrollable if keyboard appears
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- App Title ---
                Text(
                  _isLogin ? 'Welcome Back!' : 'Create Account',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isLogin
                      ? 'Log in to plan your next trip'
                      : 'Sign up to get started',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 40),

                // --- Email Field ---
                TextField(
                  controller: _emailController, // <-- Connect controller
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.email_outlined),
                    labelText: 'Email',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.none,
                ),
                const SizedBox(height: 16),

                // --- Password Field ---
                TextField(
                  controller: _passwordController, // <-- Connect controller
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.lock_outline),
                    labelText: 'Password',
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 24),

                // --- Error Message Display ---
                if (_errorMessage != null)
                  Text(
                    _errorMessage!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 8),

                // --- Submit Button (Login/Sign Up) ---
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : FilledButton(
                  onPressed: _submitForm, // <-- Connect function
                  child: Text(_isLogin ? 'Login' : 'Sign Up'),
                ),
                const SizedBox(height: 12),

                // --- Toggle (Login/Sign Up) ---
                TextButton(
                  onPressed: _isLoading ? null : _toggleFormMode, // Disable button when loading
                  child: Text(
                    _isLogin
                        ? 'Don\'t have an account? Sign Up'
                        : 'Already have an account? Login',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

