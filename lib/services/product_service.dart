import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import '../core/api_client.dart';
import '../core/constants.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';

final productServiceProvider = Provider((ref) => ProductService(ref));

class ProductService {
  final Ref ref;
  ProductService(this.ref);

  ApiClient get _api => ref.read(apiClientProvider);
  String get _branchId => ref.read(authProvider).branchId ?? '';

  Future<List<Product>> getProducts({bool all = false}) async {
    final url = _branchId.isNotEmpty
        ? '/api/admin/products?branchId=$_branchId${all ? '&all=1' : ''}'
        : '/api/admin/products';
    final response = await _api.client.get(url);
    if (response.statusCode == 200) {
      final data = response.data as List<dynamic>;
      return data
          .map((json) => Product.fromJson(json as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Gagal memuat produk');
  }

  Future<Product> createProduct({
    required String name,
    required int price,
    required String category,
    String? description,
    String? image,
    bool hasCustomization = false,
    CustomizationOptions? customizationOptions,
    bool isAvailable = true,
    int? branchPrice,
    int? grabPrice,
    Map<String, int>? sizePrices,
    Map<String, int>? grabSizePrices,
  }) async {
    final response = await _api.client.post(
      '/api/admin/products',
      data: {
        'name': name,
        'price': price,
        'category': category,
        if (description != null && description.isNotEmpty)
          'description': description,
        if (image != null && image.isNotEmpty) 'image': image,
        'hasCustomization': hasCustomization,
        if (customizationOptions != null)
          'customizationOptions': customizationOptions.toJson(),
        // Set availability for current branch
        if (_branchId.isNotEmpty)
          'productBranches': [
            {
              'branchId': _branchId,
              'isAvailable': isAvailable,
              'branchPrice': branchPrice,
              'grabPrice': grabPrice,
              if (sizePrices != null && sizePrices.isNotEmpty)
                'sizePrices': sizePrices,
              if (grabSizePrices != null && grabSizePrices.isNotEmpty)
                'grabSizePrices': grabSizePrices,
            },
          ],
      },
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return Product.fromJson(response.data as Map<String, dynamic>);
    }
    throw Exception(response.data['error'] ?? 'Gagal membuat produk');
  }

  Future<Product> updateProduct(Product product) async {
    // Harga dasar global tidak dikirim dari aplikasi kasir: satu-satunya harga
    // yang diedit di sini adalah branchPrice cabang aktif. Tanpa ini, menyimpan
    // produk atau mengganti status tersedia akan menimpa harga dasar semua
    // cabang dengan harga cabang ini.
    final body = <String, dynamic>{
      'id': product.id,
      'name': product.name,
      'category': product.category,
      'image': product.image,
      'description': product.description,
      'hasCustomization': product.hasCustomization,
      'customizationOptions': product.customizationOptions?.toJson(),
    };

    // Send branchId so backend updates ProductBranch.isAvailable and both prices.
    // Harga dikirim eksplisit termasuk null: server memperlakukan null sebagai
    // "hapus nilai", sedangkan field yang absen dipertahankan. Tanpa ini,
    // mengosongkan harga di form tidak pernah sampai ke server.
    if (_branchId.isNotEmpty) {
      body['branchId'] = _branchId;
      body['isAvailable'] = product.isAvailable;
      body['branchPrice'] = product.branchPrice;
      body['grabPrice'] = product.grabPrice;
      // Map dikirim eksplisit (termasuk kosong) agar penghapusan harga varian
      // juga sampai ke server. Server mewajibkan semua ukuran terisi saat
      // produk masih bervarian.
      body['sizePrices'] = product.sizePrices;
      body['grabSizePrices'] = product.grabSizePrices;
    }

    final response = await _api.client.put('/api/admin/products', data: body);
    if (response.statusCode == 200) {
      return Product.fromJson(response.data as Map<String, dynamic>);
    }
    throw Exception(response.data['error'] ?? 'Gagal mengupdate produk');
  }

  Future<void> deleteProduct(String productId) async {
    final response = await _api.client.delete(
      '/api/admin/products',
      data: {'id': productId},
    );
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(response.data['error'] ?? 'Gagal menghapus produk');
    }
  }

  Future<String> uploadImage(File imageFile) async {
    File fileToUpload = imageFile;

    try {
      final bytes = await imageFile.readAsBytes();
      final image = img.decodeImage(bytes);

      if (image != null) {
        bool needsResize =
            image.width > Constants.maxImageDimension ||
            image.height > Constants.maxImageDimension;

        if (needsResize) {
          final resizedImage = img.copyResize(
            image,
            width: image.width > image.height
                ? Constants.maxImageDimension
                : null,
            height: image.height >= image.width
                ? Constants.maxImageDimension
                : null,
          );
          final jpegBytes = img.encodeJpg(
            resizedImage,
            quality: Constants.imageQuality,
          );

          final tempDir = Directory.systemTemp;
          final tempFile = File(
            '${tempDir.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
          await tempFile.writeAsBytes(jpegBytes);
          fileToUpload = tempFile;
        } else {
          // If no resize needed, still compress to JPEG
          final jpegBytes = img.encodeJpg(
            image,
            quality: Constants.imageQuality,
          );
          final tempDir = Directory.systemTemp;
          final tempFile = File(
            '${tempDir.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
          await tempFile.writeAsBytes(jpegBytes);
          fileToUpload = tempFile;
        }
      }
    } catch (e) {
      // If compression fails, fallback to original file
      // print('Image compression failed: $e');
    }

    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        fileToUpload.path,
        filename: fileToUpload.path.split('/').last,
        contentType: DioMediaType('image', 'jpeg'),
      ),
    });

    final response = await _api.client.post('/api/admin/upload', data: formData);

    // Clean up temp file if we created one
    if (fileToUpload.path != imageFile.path && await fileToUpload.exists()) {
      try {
        await fileToUpload.delete();
      } catch (_) {}
    }

    if (response.statusCode == 200 && response.data['url'] != null) {
      return response.data['url'] as String;
    }
    throw Exception(response.data['error'] ?? 'Gagal upload gambar');
  }
}
