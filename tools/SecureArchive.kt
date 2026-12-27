package fr.shiftora.shiftora

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.security.SecureRandom
import java.security.MessageDigest
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

internal object SecureArchive {
    private val magic = "SHIFTORA1".toByteArray(Charsets.US_ASCII)
    private const val limit = 24 * 1024 * 1024
    private val validReceipt = Regex("receipts/[0-9]{4}-[0-9]{2}-[0-9]{2}/[0-9]+(?:-[a-f0-9]{16})?\\.jpg")
    private fun bounded(input: InputStream, max: Int): ByteArray {
        val out=ByteArrayOutputStream()
        val buffer=ByteArray(8192)
        while(true){
            val n=input.read(buffer); if(n<0)break
            require(out.size()+n<=max){"Archive too large"}
            out.write(buffer,0,n)
        }
        return out.toByteArray()
    }
    private fun cipher(mode:Int,password:String,salt:ByteArray,iv:ByteArray):Cipher {
        require(password.length in 12..256)
        val spec=PBEKeySpec(password.toCharArray(),salt,600000,256)
        val key=try{SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded}finally{spec.clearPassword()}
        try{
            return Cipher.getInstance("AES/GCM/NoPadding").apply{
                init(mode,SecretKeySpec(key,"AES"),GCMParameterSpec(128,iv))
                updateAAD(magic)
            }
        }finally{key.fill(0)}
    }
    fun export(state:String, receiptRoot:File,password:String):ByteArray {
        val stateBytes=state.toByteArray(Charsets.UTF_8)
        require(stateBytes.size<=3000000)
        val files=receiptRoot.walkTopDown().filter{it.isFile}.map{it to "receipts/"+it.relativeTo(receiptRoot).invariantSeparatorsPath}.filter{validReceipt.matches(it.second)}.toList()
        require(files.size<=2000 && files.sumOf{it.first.length()}+stateBytes.size<=limit)
        val out=ByteArrayOutputStream()
        ZipOutputStream(out).use{zip->
            zip.putNextEntry(ZipEntry("state.json"));zip.write(stateBytes);zip.closeEntry()
            for((file,name) in files){zip.putNextEntry(ZipEntry(name));file.inputStream().use{it.copyTo(zip)};zip.closeEntry()}
        }
        require(out.size()<=limit)
        val random=SecureRandom()
        val salt=ByteArray(16).also{random.nextBytes(it)}
        val iv=ByteArray(12).also{random.nextBytes(it)}
        return magic+salt+iv+cipher(Cipher.ENCRYPT_MODE,password,salt,iv).doFinal(out.toByteArray())
    }
    fun stage(input:InputStream,password:String,stage:File):String {
        val bytes=bounded(input,limit+128)
        require(bytes.size>magic.size+28+16 && bytes.copyOfRange(0,magic.size).contentEquals(magic))
        val at=magic.size
        val plain=cipher(Cipher.DECRYPT_MODE,password,bytes.copyOfRange(at,at+16),bytes.copyOfRange(at+16,at+28)).doFinal(bytes,at+28,bytes.size-at-28)
        require(plain.size<=limit)
        stage.deleteRecursively();require(stage.mkdirs())
        try{
            var total=0;var state:String?=null
            val names=mutableSetOf<String>()
            ZipInputStream(ByteArrayInputStream(plain)).use{zip->
                while(true){
                    val entry=zip.nextEntry?:break
                    require(!entry.isDirectory && names.add(entry.name)&&names.size<=2001)
                    require(entry.name=="state.json"||validReceipt.matches(entry.name))
                    val content=bounded(zip,if(entry.name=="state.json")3000000 else minOf(20*1024*1024,limit-total))
                    total+=content.size;require(total<=limit)
                    if(entry.name=="state.json")state=content.toString(Charsets.UTF_8)
                    else {val f=File(stage,entry.name);require(f.parentFile!!.mkdirs()||f.parentFile!!.isDirectory);f.writeBytes(content)}
                    zip.closeEntry()
                }
            }
            return requireNotNull(state)
        }catch(e:Exception){stage.deleteRecursively();throw e}
        finally{plain.fill(0)}
    }
    fun commit(stage:File,root:File):Int{
        val source=File(stage,"receipts")
        var count=0
        for(file in source.walkTopDown().filter{it.isFile}){
            val relative=file.relativeTo(source).invariantSeparatorsPath
            require(validReceipt.matches("receipts/$relative"))
            var dest=File(root,relative);require(dest.parentFile!!.mkdirs()||dest.parentFile!!.isDirectory)
            if(dest.exists()){
                val hash=MessageDigest.getInstance("SHA-256").digest(file.readBytes()).take(8).joinToString(""){ "%02x".format(it.toInt() and 255) }
                dest=File(dest.parentFile,"${dest.nameWithoutExtension.substringBefore('-')}-$hash.jpg")
            }
            if(!dest.exists()){
                val tmp=File.createTempFile("receipt-", ".tmp",dest.parentFile)
                try{file.copyTo(tmp,overwrite=true);require(tmp.renameTo(dest));count++}finally{tmp.delete()}
            }
        }
        stage.deleteRecursively()
        return count
    }
}
