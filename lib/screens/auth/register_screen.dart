import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _carModelController = TextEditingController();
  String _selectedRole = 'passenger'; // default: customer/passenger

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _carModelController.dispose();
    super.dispose();
  }

  void _submitRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await context.read<AuthProvider>().register(
          fullName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          phone: _phoneController.text.trim(),
          userRole: _selectedRole,
          carModel: _selectedRole == 'passenger'
              ? null
              : _carModelController.text.trim(),
        );

    if (mounted && success) {
      Navigator.pop(context); // Return to main flow
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Join CommuteShare',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose whether you want to ride as a passenger or offer rides as a driver.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 20),

                // Account Role Selection
                const Text('Register As:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Passenger (Customer)')),
                        selected: _selectedRole == 'passenger',
                        onSelected: (val) {
                          if (val) setState(() => _selectedRole = 'passenger');
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Driver')),
                        selected: _selectedRole == 'driver',
                        onSelected: (val) {
                          if (val) setState(() => _selectedRole = 'driver');
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                TextFormField(
                  controller: _nameController,
                  validator: (val) => val == null || val.isEmpty ? 'Enter your full name' : null,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _emailController,
                  validator: (val) => val == null || !val.contains('@') ? 'Enter a valid email' : null,
                  decoration: const InputDecoration(
                    labelText: 'College / Personal Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _phoneController,
                  validator: (val) => val == null || val.length < 10 ? 'Enter valid 10-digit phone' : null,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  validator: (val) => val == null || val.length < 6 ? 'Minimum 6 characters' : null,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 14),

                if (_selectedRole == 'driver') ...[
                  TextFormField(
                    controller: _carModelController,
                    validator: (val) => val == null || val.isEmpty ? 'Enter your car model' : null,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Model (e.g. Honda City)',
                      hintText: 'e.g. Maruti Swift / Honda City',
                      prefixIcon: Icon(Icons.directions_car_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                const SizedBox(height: 16),
                Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: AppTheme.electricTealGradient,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: AppTheme.glowShadow,
                  ),
                  child: ElevatedButton(
                    onPressed: auth.isLoading ? null : _submitRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: auth.isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            'Register as ${_selectedRole == 'passenger' ? 'Customer' : 'Driver'}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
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
