/// <summary>Trägt unter Windows das atomare Ersetzen aus Atlas.WinBase.Files in TAtomicFile.Replacer ein
/// (Framework-Feature Documents).</summary>
/// <remarks>
/// Framework-Feature "Documents", Root: Dateien atomar ersetzen. Install trägt
/// TAtlasAtomicReplace (Atlas.WinBase.Files, dasselbe Ersetzen wie im Plugin)
/// in TAtomicFile.Replacer ein: POSIX-Ersetzen, das auch gelingt, solange
/// andere die Datei lesen und Löschen teilen, mit Rückfall auf MoveFileEx und
/// Wiederholungen, solange ein fremdes Programm die Datei kurz sperrt. Dazu
/// TAtlasAtomicReplace.Keep in TAtomicFile.Keeper: Zugriffsrechte, Besitzer,
/// Attribute, Erstellungszeit und benannte Datenströme der alten Datei gehen
/// auf die neue über; schreibgeschützte Dateien bleiben, Dateien mit weiteren
/// Namen (Hardlinks) schreibt TAtomicFile an Ort und Stelle.</remarks>
unit Atlas.Windows.Documents.AtomicReplace;

interface

uses
  Atlas.Text.TestSeam;

type
  TWindowsAtomicReplace = record
  public
    /// <summary>Trägt TAtlasAtomicReplace.Replace in TAtomicFile.Replacer und TAtlasAtomicReplace.Keep in
    /// TAtomicFile.Keeper ein.</summary>
    class procedure Install; static;
    /// <summary>Nimmt beide wieder heraus (für Tests).</summary>
    [TestSeam]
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
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Result := TAtomicTargetKind.Replaceable;
      case TAtlasAtomicReplace.Keep(ASource, ATarget) of
        TAtlasReplaceTarget.Replaceable:
          Result := TAtomicTargetKind.Replaceable;
        TAtlasReplaceTarget.Linked:
          Result := TAtomicTargetKind.Linked;
        TAtlasReplaceTarget.ReadOnly:
          Result := TAtomicTargetKind.ReadOnly;
      end;
    end;
end;

class procedure TWindowsAtomicReplace.Uninstall;
begin
  TAtomicFile.Replacer := nil;
  TAtomicFile.Keeper := nil;
end;

end.
