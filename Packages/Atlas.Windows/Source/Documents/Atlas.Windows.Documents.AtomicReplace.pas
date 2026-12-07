unit Atlas.Windows.Documents.AtomicReplace;

// Platform-Feature "Documents", Root: Dateien atomar ersetzen. Install trägt
// TAtlasAtomicReplace (Atlas.WinBase.Files, dasselbe Ersetzen wie im Plugin)
// in TAtomicFile.Replacer ein: POSIX-Ersetzen, das auch gelingt, solange
// andere die Datei lesen und Löschen teilen, mit Rückfall auf MoveFileEx und
// Wiederholungen, solange ein fremdes Programm die Datei kurz sperrt.

interface

type
  TWindowsAtomicReplace = record
  public
    /// <summary>Trägt TAtlasAtomicReplace.Replace in TAtomicFile.Replacer ein.</summary>
    class procedure Install; static;
    /// <summary>Nimmt es wieder heraus.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.WinBase.Files,
  Atlas.Common.Documents.AtomicFile;

{ TWindowsAtomicReplace }

class procedure TWindowsAtomicReplace.Install;
begin
  TAtomicFile.Replacer :=
    function(const ASource, ATarget: string): Boolean
    var
      mError: Cardinal;
    begin
      Result := TAtlasAtomicReplace.Replace(ASource, ATarget, mError);
    end;
end;

class procedure TWindowsAtomicReplace.Uninstall;
begin
  TAtomicFile.Replacer := nil;
end;

end.
