package dev.supsuphae.recipe_slot_manager

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.util.concurrent.Executors

/**
 * Dart `recognizeText` 가 보낸 이미지 바이트에서 글자를 줄 단위로 읽는다 (ML Kit 한국어 모델,
 * 라틴 글자도 함께 읽는다). 이미지는 작업 스레드에서 줄여 읽고, 결과는 메인 스레드로 온다.
 */
class OcrChannel : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "recipe_slot_manager/ocr"

        /** 긴 변을 이 길이 이하로 줄여 읽는다. 사진을 잘못 골라도 메모리가 크게 늘지 않는다. */
        private const val MAX_SIDE = 4096
    }

    // Made on first use, not at app start: a failure here then breaks only text
    // reading instead of stopping the activity from starting.
    private var recognizer: TextRecognizer? = null
    private val decoder = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "recognize") return result.notImplemented()
        val bytes = call.arguments as? ByteArray
            ?: return result.error("arguments", "이미지 데이터가 없습니다", null)
        decoder.execute {
            val bitmap = decode(bytes)
            if (bitmap == null) {
                main.post { result.error("image", "이미지를 열지 못했습니다", null) }
                return@execute
            }
            val reader = try {
                recognizer ?: TextRecognition.getClient(KoreanTextRecognizerOptions.Builder().build())
                    .also { recognizer = it }
            } catch (e: RuntimeException) {
                main.post { result.error("ocr", e.message, null) }
                return@execute
            }
            reader.process(InputImage.fromBitmap(bitmap, rotationOf(bytes)))
                .addOnSuccessListener { text ->
                    result.success(rows(text.textBlocks.flatMap { it.lines }))
                }
                .addOnFailureListener { e -> result.error("ocr", e.message, null) }
        }
    }

    /**
     * Lines top to bottom. Text on the same row (a name on the left and its value on the
     * right, or a row of tiles) is joined left to right with a tab, so the reader can pair
     * them. A row is text whose middle is within half a letter height. Lines without a box
     * keep their own row, in the order ML Kit gave them.
     */
    private fun rows(lines: List<Text.Line>): List<String> {
        val boxed = lines.filter { it.boundingBox != null }.sortedBy { it.boundingBox!!.centerY() }
        val rows = mutableListOf<MutableList<Text.Line>>()
        for (line in boxed) {
            val box = line.boundingBox!!
            val first = rows.lastOrNull()?.first()?.boundingBox
            if (first != null &&
                kotlin.math.abs(first.centerY() - box.centerY()) < minOf(first.height(), box.height()) / 2
            ) {
                rows.last().add(line)
            } else {
                rows.add(mutableListOf(line))
            }
        }
        return rows.map { row -> row.sortedBy { it.boundingBox!!.left }.joinToString("\t") { it.text } } +
            lines.filter { it.boundingBox == null }.map { it.text }
    }

    /** 긴 변이 [MAX_SIDE] 이하가 되도록 2의 거듭제곱 배율로 줄여 읽는다. */
    private fun decode(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > MAX_SIDE) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }

    /**
     * JPEG EXIF 방향을 시계 방향 회전 각도로 바꾼다. 세로로 찍은 사진은 옆으로 누운 채
     * 저장되므로, 이 각도를 알려 줘야 ML Kit 이 글자를 바로 세워 읽는다. EXIF 가 없으면 0.
     */
    private fun rotationOf(bytes: ByteArray): Int =
        when (
            runCatching {
                ExifInterface(ByteArrayInputStream(bytes))
                    .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        ) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            else -> 0
        }

    /** 액티비티가 끝날 때 부른다. */
    fun dispose() {
        recognizer?.close()
        recognizer = null
        decoder.shutdown()
    }
}
