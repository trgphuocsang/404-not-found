import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String?> pickAvatarFromGallery(String userId) async {
  final image = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (image == null) return null;

  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setString(
    'profile_avatar_$userId',
    image.path,
  );
  if (!saved) {
    throw StateError('Không thể lưu ảnh đại diện đã chọn.');
  }
  return image.path;
}
