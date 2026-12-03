from pathlib import Path
from docx import Document
from docx.shared import Cm, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.section import WD_SECTION
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.text import WD_BREAK

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'laporan'
OUT.mkdir(exist_ok=True)
DOCX=OUT/'240605110088_Erai Bagusalim_A_Laporan Praktikum Modul 13.docx'

def set_cell_shading(cell, color):
    tcPr=cell._tc.get_or_add_tcPr(); shd=OxmlElement('w:shd'); shd.set(qn('w:fill'),color); tcPr.append(shd)
def cell_margin(cell, top=80, start=100, bottom=80, end=100):
    tc=cell._tc; tcPr=tc.get_or_add_tcPr(); tcMar=tcPr.first_child_found_in('w:tcMar')
    if tcMar is None: tcMar=OxmlElement('w:tcMar'); tcPr.append(tcMar)
    for n,v in [('top',top),('start',start),('bottom',bottom),('end',end)]:
        x=tcMar.find(qn(f'w:{n}'))
        if x is None: x=OxmlElement(f'w:{n}'); tcMar.append(x)
        x.set(qn('w:w'),str(v)); x.set(qn('w:type'),'dxa')
def set_repeat_table_header(row):
    trPr=row._tr.get_or_add_trPr(); rep=OxmlElement('w:tblHeader'); rep.set(qn('w:val'),'true'); trPr.append(rep)
def set_borders(table, color='808080'):
    tblPr=table._tbl.tblPr; borders=OxmlElement('w:tblBorders')
    for side in ('top','left','bottom','right','insideH','insideV'):
        e=OxmlElement(f'w:{side}'); e.set(qn('w:val'),'single'); e.set(qn('w:sz'),'5'); e.set(qn('w:color'),color); borders.append(e)
    tblPr.append(borders)
def set_keep(paragraph, next_=False):
    pPr=paragraph._p.get_or_add_pPr(); el=OxmlElement('w:keepNext' if next_ else 'w:keepLines'); pPr.append(el)
def add_field(run, code):
    fld=OxmlElement('w:fldSimple'); fld.set(qn('w:instr'),code); run._r.addnext(fld)
def add_page_number(paragraph):
    paragraph.alignment=WD_ALIGN_PARAGRAPH.CENTER
    run=paragraph.add_run('Halaman '); run.font.name='Times New Roman'; run._element.rPr.rFonts.set(qn('w:eastAsia'),'Times New Roman')
    fld=OxmlElement('w:fldSimple'); fld.set(qn('w:instr'),'PAGE'); paragraph._p.append(fld)
def add_run(p,text,bold=False,italic=False,size=12,color=None):
    r=p.add_run(text); r.bold=bold; r.italic=italic; r.font.name='Times New Roman'; r._element.rPr.rFonts.set(qn('w:eastAsia'),'Times New Roman'); r.font.size=Pt(size)
    if color:r.font.color.rgb=RGBColor.from_string(color)
    return r
def normal_p(doc,text='',align=None,first=True,space_after=4):
    p=doc.add_paragraph(); p.style='Normal'; p.alignment=align or WD_ALIGN_PARAGRAPH.JUSTIFY; pf=p.paragraph_format; pf.line_spacing=1.3; pf.space_after=Pt(space_after); pf.first_line_indent=Cm(.75) if first else Cm(0); add_run(p,text); return p
def heading(doc,text,level=1):
    p=doc.add_paragraph(); p.style=f'Heading {level}'; p.paragraph_format.space_before=Pt(9 if level==1 else 6); p.paragraph_format.space_after=Pt(4); set_keep(p,True); add_run(p,text,bold=True,size=14 if level==1 else 12); return p
def bullet(doc,text):
    p=doc.add_paragraph(); p.style='Normal'; p.paragraph_format.left_indent=Cm(.65); p.paragraph_format.first_line_indent=Cm(-.45); p.paragraph_format.line_spacing=1.25; p.paragraph_format.space_after=Pt(2); add_run(p,'•  ',size=12); add_run(p,text,size=12); return p
def table(doc, headers, rows, widths=None):
    t=doc.add_table(rows=1, cols=len(headers)); t.alignment=WD_TABLE_ALIGNMENT.CENTER; t.autofit=False; set_borders(t); hdr=t.rows[0]; set_repeat_table_header(hdr)
    for i,h in enumerate(headers):
        c=hdr.cells[i]; set_cell_shading(c,'D9E2F3'); cell_margin(c); p=c.paragraphs[0]; p.alignment=WD_ALIGN_PARAGRAPH.CENTER; add_run(p,h,bold=True,size=10)
        if widths:c.width=Cm(widths[i])
    for row in rows:
        cells=t.add_row().cells
        for i,v in enumerate(row):
            cell=cells[i]; cell_margin(cell); cell.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.CENTER
            if widths:cell.width=Cm(widths[i])
            p=cell.paragraphs[0]; p.paragraph_format.space_after=Pt(0); p.paragraph_format.line_spacing=1.05; add_run(p,v,size=9)
    doc.add_paragraph().paragraph_format.space_after=Pt(1)
    return t
def caption(doc,text):
    p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER; p.paragraph_format.space_before=Pt(2);p.paragraph_format.space_after=Pt(8); add_run(p,text,italic=True,size=9); return p
def image_pair(doc, left, right):
    t=doc.add_table(rows=1,cols=2);t.alignment=WD_TABLE_ALIGNMENT.CENTER;t.autofit=False
    for c,item in zip(t.rows[0].cells,[left,right]):
        c.width=Cm(7.3); c.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.TOP; cell_margin(c,40,40,40,40)
        p=c.paragraphs[0];p.alignment=WD_ALIGN_PARAGRAPH.CENTER;p.paragraph_format.space_after=Pt(2)
        p.add_run().add_picture(str(ROOT/'evidence'/'screenshots'/item[0]),width=Cm(4.35))
        cap=c.add_paragraph();cap.alignment=WD_ALIGN_PARAGRAPH.CENTER;cap.paragraph_format.space_after=Pt(2);add_run(cap,item[1],italic=True,size=8)
    return t

D=Document(); sec=D.sections[0]; sec.top_margin=Cm(2.5);sec.bottom_margin=Cm(2.2);sec.left_margin=Cm(3);sec.right_margin=Cm(2.5)
styles=D.styles
styles['Normal'].font.name='Times New Roman';styles['Normal']._element.rPr.rFonts.set(qn('w:eastAsia'),'Times New Roman');styles['Normal'].font.size=Pt(12)
for s in ['Heading 1','Heading 2']:
    styles[s].font.name='Times New Roman';styles[s]._element.rPr.rFonts.set(qn('w:eastAsia'),'Times New Roman')
# Cover
for _ in range(3): D.add_paragraph()
p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;add_run(p,'LAPORAN PRAKTIKUM MOBILE PROGRAMMING',bold=True,size=13)
p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;add_run(p,'MODUL XIII – OPERASI CRUD (CREATE, READ, UPDATE, DELETE)',bold=True,size=13)
p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;add_run(p,'DI FLUTTER DENGAN REST API',bold=True,size=13)
p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;p.paragraph_format.space_before=Pt(18);p.add_run().add_picture(str(ROOT/'evidence'/'template'/'logo.png'),width=Cm(4.2))
for _ in range(2):D.add_paragraph()
for label,value in [('Nama','Erai Bagusalim'),('NIM','240605110088'),('Kelas','Mobile Programming Practicum A'),('Proyek','flutter_crud_api'),('Tanggal Praktikum','09 November 2026')]:
    p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;p.paragraph_format.space_after=Pt(1);add_run(p,f'{label:<18}: {value}',size=12)
for _ in range(3):D.add_paragraph()
for x in ['JURUSAN TEKNIK INFORMATIKA','FAKULTAS SAINS DAN TEKNOLOGI','UNIVERSITAS ISLAM NEGERI MAULANA MALIK IBRAHIM','MALANG','GANJIL 2026/2027']:
    p=D.add_paragraph();p.alignment=WD_ALIGN_PARAGRAPH.CENTER;p.paragraph_format.space_after=Pt(1);add_run(p,x,bold=True,size=12)
D.add_page_break()
# Header/footer
for section in D.sections:
    section.different_first_page_header_footer = True
    footer=section.footer.paragraphs[0]; add_page_number(footer)
# Content
heading(D,'I. Tujuan Praktikum')
normal_p(D,'Praktikum ini bertujuan menerapkan pengelolaan data dinamis dengan operasi Create, Read, Update, dan Delete (CRUD) pada aplikasi Flutter yang berkomunikasi dengan REST API JSONPlaceholder. Aplikasi dibuat dengan nama flutter_crud_api dan diuji pada emulator Android.')
for x in [
'Memahami pemetaan operasi CRUD ke metode HTTP: POST untuk membuat data, PUT untuk memperbarui data, dan DELETE untuk menghapus data.',
'Menggunakan package http untuk mengirim request JSON, membaca status respons server, serta menangani kegagalan HTTP, timeout, dan gangguan jaringan.',
'Memodelkan respons JSON sebagai objek Post dan mengelola state createdPost agar Card pada antarmuka selalu merefleksikan data terbaru.',
'Membangun UI interaktif menggunakan Scaffold, Card, AlertDialog, TextField, PopupMenuButton, FloatingActionButton, dan SnackBar.',
'Menerapkan setState() secara aman untuk memperbarui UI setelah respons asynchronous selesai, tanpa memperbarui widget yang sudah tidak mounted.'
]: bullet(D,x)
heading(D,'II. Langkah Kerja')
normal_p(D,'Proyek Flutter dibuat dengan nama flutter_crud_api. Dependensi http, intl, dan google_fonts ditambahkan pada pubspec.yaml. Font Montserrat dan Open Sans dibundel sebagai aset aplikasi agar penggunaan tipografi tetap tersedia ketika emulator tidak mengambil font dari jaringan. Izin INTERNET juga ditambahkan pada AndroidManifest.xml karena aplikasi mengakses JSONPlaceholder.')
heading(D,'1. Struktur data dan state aplikasi',2)
normal_p(D,'Class Post memuat id, userId, title, body, dan createdAt. Factory Post.fromJson() mengubah JSON dari server menjadi objek Dart. HomePage menggunakan StatefulWidget dengan variabel Post? createdPost. Saat nilainya null, body menampilkan pesan awal. Saat terisi, body menampilkan Card berisi identitas post, judul, isi, dan waktu berformat WIB.')
heading(D,'2. Pembuatan data (Create)',2)
normal_p(D,'Tombol FloatingActionButton membuka AlertDialog Tambah Post dengan dua TextField: Nama sebagai title dan Pekerjaan sebagai body. Setelah validasi input, createPost() mengirim HTTP POST ke https://jsonplaceholder.typicode.com/posts dengan Content-Type application/json dan payload JSON title, body, serta userId bernilai 1. Respons hanya dianggap berhasil jika status code 201. Data respons diparsing lalu assigned ke createdPost di dalam setState(), sehingga Card langsung muncul dan SnackBar hijau memberi notifikasi keberhasilan.')
heading(D,'3. Pembacaan dan penyajian data (Read)',2)
normal_p(D,'Pada modul ini Read direalisasikan dengan menampilkan respons post yang telah dibuat pada Card. Card memuat id, userId, title, body, dan createdAt. Penggunaan createdPost sebagai sumber state tunggal menjaga tampilan konsisten dengan respons terakhir yang berhasil diterima server.')
heading(D,'4. Pembaruan data (Update)',2)
normal_p(D,'PopupMenuButton di sisi judul Card menyediakan opsi Update. Dialog Update Post mengisi TextField dari createdPost agar pengguna dapat mengubah data. updatePost() mengirim HTTP PUT ke endpoint /posts/1 dengan id 1, sebagaimana ketentuan modul dan dukungan contoh JSONPlaceholder. Jika menerima status 200, state createdPost diganti dengan respons terbaru melalui setState(). Waktu createdAt sebelumnya dipertahankan dan SnackBar hijau menampilkan status berhasil diperbarui.')
heading(D,'5. Penghapusan data (Delete)',2)
normal_p(D,'Opsi Delete membuka AlertDialog Konfirmasi Hapus untuk mencegah penghapusan tanpa persetujuan. Bila pengguna menekan Hapus, deletePost() mengirim HTTP DELETE ke /posts/{id}. Status 200 menyebabkan createdPost diatur menjadi null melalui setState(). UI otomatis kembali ke tampilan awal dan SnackBar hijau mengonfirmasi bahwa post telah dihapus.')
heading(D,'6. Error handling dan pengujian',2)
normal_p(D,'Seluruh request dibatasi timeout 10 detik dan dibungkus try-catch. Status yang tidak sesuai, timeout, dan kegagalan jaringan menampilkan SnackBar merah tanpa menghapus data yang masih valid. Tombol tambah dikunci ketika request masih berlangsung serta LinearProgressIndicator ditampilkan agar request tidak dilakukan berulang. Pengujian otomatis mencakup alur Create–Update–Delete, validasi input kosong, status HTTP gagal, timeout, pembatalan dialog, state saat halaman ditutup, format WIB, payload request, dan penggunaan ID respons saat penghapusan.')
table(D,['Operasi','Method / endpoint','Respons sukses','Perubahan state'],[
['Create','POST /posts','201 Created','createdPost berisi Post dari JSON'],
['Read','Render createdPost di Card','—','Card mengikuti nilai createdPost'],
['Update','PUT /posts/1','200 OK','createdPost diganti respons terbaru'],
['Delete','DELETE /posts/{id}','200 OK','createdPost = null'],
], [2.0,4.0,2.3,6.0])
normal_p(D,'Bukti eksekusi: flutter analyze menghasilkan “No issues found” dan flutter test menghasilkan 14 test passed. APK debug berhasil dibangun pada build/app/outputs/flutter-apk/app-debug.apk. Pengujian manual dilakukan pada Android emulator Pixel 9 (emulator-5556), dengan data uji “Erai Bagusalim” dan “Mahasiswa Teknik Informatika”.',first=False)
heading(D,'III. Screenshot Hasil')
normal_p(D,'Seluruh gambar berikut merupakan tangkapan layar runtime dari emulator Android untuk proyek flutter_crud_api. Urutan gambar mengikuti alur operasi aplikasi.',first=False)
image_pair(D,('01_tampilan_awal.png','Gambar 1. Tampilan awal ketika createdPost masih null.'),('02_dialog_tambah.png','Gambar 2. AlertDialog Tambah Post dengan field Nama dan Pekerjaan.'))
image_pair(D,('03_card_create_success.png','Gambar 3. POST berhasil: Card ID 101 dan SnackBar hijau “Post berhasil dibuat”.'),('04_dialog_update.png','Gambar 4. AlertDialog Update Post menampilkan data sebelumnya pada field.'))
image_pair(D,('06_update_success.png','Gambar 5. PUT berhasil: Card berisi ID 1, data terbaru, dan waktu WIB.'),('05_dialog_delete_confirm.png','Gambar 6. Dialog Konfirmasi Hapus sebelum request DELETE dikirim.'))
image_pair(D,('07_delete_success.png','Gambar 7. DELETE berhasil: UI kembali ke keadaan awal dengan SnackBar hijau.'),('08_validasi_gagal.png','Gambar 8. Validasi input kosong menampilkan SnackBar merah.'))
heading(D,'IV. Kesimpulan')
normal_p(D,'Aplikasi flutter_crud_api berhasil menerapkan operasi CRUD berbasis REST API pada Flutter. createPost() memakai POST dan status 201 untuk membuat post; updatePost() memakai PUT ke endpoint /posts/1 dan status 200 untuk memperbarui post; sedangkan deletePost() memakai DELETE ke endpoint berdasarkan ID post dan status 200 untuk menghapusnya. JSON respons dipetakan menjadi objek Post agar data terstruktur di sisi client.')
normal_p(D,'Variabel state createdPost menjadi pusat kondisi antarmuka. Nilai null menghasilkan tampilan awal; nilai Post menghasilkan Card dengan data respons. Pemanggilan setState() setelah operasi berhasil membuat Flutter menjalankan build ulang sehingga perubahan create, update, dan delete langsung terlihat tanpa berpindah halaman. AlertDialog mengatur alur input tambah/edit serta konfirmasi hapus, sedangkan SnackBar memberikan umpan balik hijau untuk keberhasilan dan merah untuk validasi atau error.')
normal_p(D,'Hasil verifikasi menunjukkan analisis statis tanpa issue, 14 automated test lulus, dan APK debug berhasil dibangun serta dipasang pada emulator Android. Karena JSONPlaceholder adalah API simulasi, operasi POST, PUT, dan DELETE memberikan respons yang dapat ditampilkan tetapi tidak dimaksudkan sebagai penyimpanan data permanen pada server publik.',space_after=0)
D.core_properties.title='Laporan Praktikum Modul XIII – Operasi CRUD Flutter dengan REST API';D.core_properties.author='Erai Bagusalim (240605110088)';D.core_properties.subject='Mobile Programming Practicum A'
D.save(DOCX)
print(DOCX)
