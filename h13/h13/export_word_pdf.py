from pathlib import Path
import win32com.client
import pythoncom
p=Path('laporan/240605110088_Erai Bagusalim_A_Laporan Praktikum Modul 13.docx').resolve()
out=p.with_suffix('.pdf')
pythoncom.CoInitialize()
word=None; doc=None
try:
    word=win32com.client.DispatchEx('Word.Application')
    word.Visible=False; word.DisplayAlerts=0; word.AutomationSecurity=3
    doc=word.Documents.Open(str(p),ReadOnly=True,AddToRecentFiles=False)
    doc.Repaginate()
    doc.ExportAsFixedFormat(str(out),17)
    print(out)
finally:
    if doc: doc.Close(False)
    if word: word.Quit()
    pythoncom.CoUninitialize()
