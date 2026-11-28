import 'package:material_ui/material_ui.dart';

/// The Stocks overview. Step 1 only has the route; the screen is built in
/// step 3.
class StocksScreen extends StatelessWidget {
  const StocksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stocks')),
      body: const Center(child: Text('Your stocks will show here.')),
    );
  }
}
