import 'package:flutter/material.dart';
import 'package:disk_space_2/disk_space_2.dart';

class StorageInfoScreen extends StatefulWidget {
  const StorageInfoScreen({super.key});

  @override
  State<StorageInfoScreen> createState() => _StorageInfoScreenState();
}

class _StorageInfoScreenState extends State<StorageInfoScreen> {
  double? _totalSpace;
  double? _freeSpace;
  double? _usedSpace;
  double? _usedPercentage;
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _getStorageInfo();
  }

  Future<void> _getStorageInfo() async {
    try {
      if (!mounted) return;
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });

      final total = await DiskSpace.getTotalDiskSpace;
      final free = await DiskSpace.getFreeDiskSpace;

      if (!mounted) return;
      if (total != null && free != null) {
        setState(() {
          _totalSpace = total;
          _freeSpace = free;
          _usedSpace = total - free;
          if (total > 0) {
            _usedPercentage = (_usedSpace! / total) * 100;
          }
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage =
              'No se pudo obtener la información del almacenamiento.';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error al acceder al almacenamiento: $e';
        _isLoading = false;
      });
    }
  }

  String _formatStorage(double? mb) {
    if (mb == null) return 'N/A';
    return '${(mb / 1024).toStringAsFixed(2)} GB';
  }

  Color _getPercentageColor(double? percentage) {
    if (percentage == null) return Colors.grey;
    if (percentage < 70) return Colors.green;
    if (percentage < 85) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Info. de Almacenamiento'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _getStorageInfo,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _buildBody(context),
      floatingActionButton: _isLoading || _errorMessage.isNotEmpty
          ? null
          : FloatingActionButton(
              onPressed: _getStorageInfo,
              tooltip: 'Actualizar información',
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.colorScheme.onPrimary,
              child: const Icon(Icons.refresh),
            ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline,
                  color: Theme.of(context).colorScheme.error, size: 48),
              const SizedBox(height: 16),
              Text(_errorMessage, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
                onPressed: _getStorageInfo,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(8.0),
      children: [
        _buildProgressCard(context),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.storage),
                title: const Text('Capacidad total'),
                trailing: Text(_formatStorage(_totalSpace),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.memory),
                title: const Text('Espacio utilizado'),
                trailing: Text(_formatStorage(_usedSpace),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('Espacio disponible'),
                trailing: Text(_formatStorage(_freeSpace),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            'Recomendaciones',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
        ..._getRecommendationTiles(),
      ],
    );
  }

  Widget _buildProgressCard(BuildContext context) {
    final percentageValue = (_usedPercentage ?? 0.0) / 100.0;
    final percentageColor = _getPercentageColor(_usedPercentage);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Uso de Almacenamiento',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: percentageValue,
              minHeight: 12,
              // ignore: deprecated_member_use
              backgroundColor: percentageColor.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation<Color>(percentageColor),
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(_usedPercentage ?? 0.0).toStringAsFixed(1)}% utilizado',
                  style: TextStyle(
                      color: percentageColor, fontWeight: FontWeight.bold),
                ),
                Text(_formatStorage(_usedSpace)),
              ],
            )
          ],
        ),
      ),
    );
  }

  List<Widget> _getRecommendationTiles() {
    final tiles = <Widget>[];
    if (_usedPercentage != null) {
      if (_usedPercentage! > 85) {
        tiles.add(
          const ListTile(
            leading: Icon(Icons.warning, color: Colors.red),
            title: Text('Almacenamiento crítico'),
            subtitle: Text('Libere espacio urgentemente.'),
          ),
        );
      } else if (_usedPercentage! > 70) {
        tiles.add(
          const ListTile(
            leading: Icon(Icons.info, color: Colors.orange),
            title: Text('Almacenamiento moderado'),
            subtitle: Text('Considere liberar espacio.'),
          ),
        );
      } else {
        tiles.add(
          const ListTile(
            leading: Icon(Icons.check_circle, color: Colors.green),
            title: Text('Almacenamiento saludable'),
          ),
        );
      }
    }
    tiles.add(const ListTile(
      leading: Icon(Icons.phone_android),
      title: Text('Los datos se almacenan localmente en el dispositivo.'),
    ));
    return tiles;
  }
}
