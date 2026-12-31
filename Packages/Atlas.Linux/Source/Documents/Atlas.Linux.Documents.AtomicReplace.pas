/// <summary>Behält beim atomaren Ersetzen unter Linux Rechte, Besitzer und Attribute der alten Datei (Framework-Feature
/// Documents).</summary>
/// <remarks>
/// Framework-Feature "Documents" für Linux: Gegenstück zu
/// Atlas.Windows.Documents.AtomicReplace. Ersetzt wird unter Linux mit rename(2)
/// (Rückfallweg von TAtomicFile); hier steht, was dabei von der alten Datei
/// bleiben soll. Install trägt Keep in TAtomicFile.Keeper ein:
/// - Zugriffsrechte (Modus), Besitzer und Gruppe sowie erweiterte Attribute
///   (darin ACLs) gehen von der alten Datei auf die Nachbardatei über. Eine neue
///   Datei bekäme sonst die Rechte nach umask und den Besitzer des Schreibers.
///   Was dem Schreiber nicht erlaubt ist (fremder Besitzer ohne root), bleibt
///   still aus.
/// - Schreibgeschützt ist eine Datei, in die der Prozess nicht schreiben darf
///   oder für die niemand ein Schreibrecht hat. rename(2) fragt nur das Recht am
///   Ordner und überginge das.
/// - Hat die Datei weitere Namen (Hardlinks), meldet Keep das: TAtomicFile
///   schreibt dann an Ort und Stelle, sonst zeigten die anderen Namen weiter auf
///   den alten Inhalt.</remarks>
unit Atlas.Linux.Documents.AtomicReplace;

interface

uses
  Atlas.Common.Documents.AtomicFile,
  Atlas.Text.TestSeam;

type
  TLinuxAtomicReplace = record
  public
    /// <summary>Trägt Keep in TAtomicFile.Keeper ein.</summary>
    class procedure Install; static;
    /// <summary>Nimmt es wieder heraus (für Tests).</summary>
    [TestSeam]
    class procedure Uninstall; static;
    /// <summary>Überträgt Modus, Besitzer, Gruppe und erweiterte Attribute von ATarget auf ASource und sagt, wie
    /// ATarget zu ersetzen ist; ohne ATarget Replaceable.</summary>
    class function Keep(const ASource, ATarget: string): TAtomicTargetKind; static;
  end;

implementation

uses
  System.SysUtils,
  BaseUnix;

const
  // Schreibrecht für Besitzer, Gruppe oder andere (oktal 222).
  cAnyWriteBit = $92;
  // Rechte samt setuid, setgid und Sticky-Bit (oktal 7777).
  cModeBits = $FFF;
  // "Nicht ändern" für chown.
  cKeepOwner = High(Cardinal);
  cMaxAttributeBytes = 65536;

function listxattr(APath, AList: PAnsiChar; ASize: NativeUInt): NativeInt; cdecl; external 'c' name 'listxattr';
function getxattr(APath, AName: PAnsiChar; AValue: Pointer; ASize: NativeUInt): NativeInt; cdecl;
  external 'c' name 'getxattr';
function setxattr(APath, AName: PAnsiChar; AValue: Pointer; ASize: NativeUInt; AFlags: Integer): Integer; cdecl;
  external 'c' name 'setxattr';

/// <summary>Erweiterte Attribute (user.*, ACLs, Sicherheitskennung) von ATarget auf ASource; was das Dateisystem
/// oder die Rechte nicht hergeben, bleibt aus.</summary>
procedure CopyAttributes(const ASource, ATarget: UTF8String);
var
  mNames, mValue: TBytes;
  mLength, mSize: NativeInt;
  mOffset: Integer;
  mName: PAnsiChar;
begin
  mLength := listxattr(PAnsiChar(ATarget), nil, 0);
  if (mLength <= 0) or (mLength > cMaxAttributeBytes) then
  begin
    Exit;
  end;
  SetLength(mNames, mLength);
  mLength := listxattr(PAnsiChar(ATarget), PAnsiChar(@mNames[0]), Length(mNames));
  mOffset := 0;
  // Die Liste besteht aus Namen, jeder mit #0 abgeschlossen.
  while mOffset < mLength do
  begin
    mName := PAnsiChar(@mNames[mOffset]);
    mSize := getxattr(PAnsiChar(ATarget), mName, nil, 0);
    if (mSize >= 0) and (mSize <= cMaxAttributeBytes) then
    begin
      SetLength(mValue, mSize + 1);
      mSize := getxattr(PAnsiChar(ATarget), mName, @mValue[0], mSize);
      if mSize >= 0 then
      begin
        setxattr(PAnsiChar(ASource), mName, @mValue[0], mSize, 0);
      end;
    end;
    Inc(mOffset, Integer(StrLen(mName)) + 1);
  end;
end;

{ TLinuxAtomicReplace }

class function TLinuxAtomicReplace.Keep(const ASource, ATarget: string): TAtomicTargetKind;
var
  mSource, mTarget: UTF8String;
  mInfo: Stat;
begin
  Result := TAtomicTargetKind.Replaceable;
  mSource := UTF8String(ASource);
  mTarget := UTF8String(ATarget);
  if fpStat(PAnsiChar(mTarget), mInfo) <> 0 then
  begin
    Exit;
  end;
  if ((mInfo.st_mode and cAnyWriteBit) = 0) or (fpAccess(PAnsiChar(mTarget), W_OK) <> 0) then
  begin
    Exit(TAtomicTargetKind.ReadOnly);
  end;
  if mInfo.st_nlink > 1 then
  begin
    Exit(TAtomicTargetKind.Linked);
  end;
  // Erst Besitzer und Gruppe (chown löscht setuid und setgid), dann der Modus. Darf der Prozess den Besitzer
  // nicht setzen, wenigstens die Gruppe.
  if fpChown(PAnsiChar(mSource), mInfo.st_uid, mInfo.st_gid) <> 0 then
  begin
    fpChown(PAnsiChar(mSource), cKeepOwner, mInfo.st_gid);
  end;
  fpChmod(PAnsiChar(mSource), mInfo.st_mode and cModeBits);
  CopyAttributes(mSource, mTarget);
end;

class procedure TLinuxAtomicReplace.Install;
begin
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Result := TLinuxAtomicReplace.Keep(ASource, ATarget);
    end;
end;

class procedure TLinuxAtomicReplace.Uninstall;
begin
  TAtomicFile.Keeper := nil;
end;

end.
