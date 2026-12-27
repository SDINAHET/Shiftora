package fr.shiftora.shiftora
import java.io.File
import java.nio.file.Files
fun main(){
    val temp=Files.createTempDirectory("shiftora-test").toFile()
    try{
        val root=File(temp,"photos")
        val photo=File(root,"2026-12-27/123.jpg");photo.parentFile!!.mkdirs();photo.writeBytes(byteArrayOf(1,2,3))
        val encrypted=SecureArchive.export("{\"schema\":1}",root,"test-password-123")
        val stage=File(temp,"stage")
        check(SecureArchive.stage(encrypted.inputStream(),"test-password-123",stage)=="{\"schema\":1}")
        val restored=File(temp,"restored")
        check(SecureArchive.commit(stage,restored)==1)
        check(File(restored,"2026-12-27/123.jpg").readBytes().contentEquals(byteArrayOf(1,2,3)))
        check(runCatching{SecureArchive.stage(encrypted.inputStream(),"wrong-password-123",stage)}.isFailure)
        encrypted[encrypted.lastIndex]=(encrypted.last().toInt() xor 1).toByte()
        check(runCatching{SecureArchive.stage(encrypted.inputStream(),"test-password-123",stage)}.isFailure)
        println("Secure archive round trip, wrong password and tamper tests passed")
    }finally{temp.deleteRecursively()}
}
