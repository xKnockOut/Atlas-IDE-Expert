/// <summary>Räumt Verläufe von Ordnern weg, die es nicht mehr gibt.</summary>
/// <remarks>
/// Jede Ablage räumt nur in ihrem eigenen Verlauf auf (TAtlasLocalHistoryStore.CleanUp). Der Verlauf eines gelöschten
/// Projekts oder Worktrees bliebe sonst für immer liegen, mit allen Quelltexten darin.
/// Damit sich erkennen lässt, wozu eine Ablage gehört, steht ihr Ordner in cRootName, darunter die Seriennummer seines
/// Datenträgers: Der Name der Ablage enthält nur einen Hashwert. Gelöscht wird eine Ablage, wenn
/// - ihr Ordner fehlt, sein Laufwerk aber da ist (ein abgezogenes Laufwerk ist kein gelöschtes Projekt)
///   und der Datenträger darin derselbe (#4346); ohne notierte Seriennummer zählt nur das Laufwerk,
/// - ihr Index länger nicht geschrieben wurde, als selbst Marken bleiben,
/// - niemand ihre Sperrdatei hält.
/// </remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Abandoned;

interface

type
  /// <summary>Verläufe ohne ihren Ordner.</summary>
  TAtlasLocalHistoryAbandoned = class
  public const
    /// <summary>Index einer Ablage.</summary>
    cIndexName = 'index.json';
    /// <summary>Sperrdatei einer Ablage.</summary>
    cLockName = 'index.lock';
    /// <summary>Datei einer Ablage mit dem Ordner, zu dem sie gehört.</summary>
    cRootName = 'root.txt';
  private
    /// <summary>Seriennummer des Datenträgers, auf dem ARoot liegt; '' unbekannt (nicht unter Windows, Laufwerk fehlt).
    /// </summary>
    class function VolumeOf(const ARoot: string): string; static;
    /// <summary>Gehört die Ablage AStore zu einem Ordner, den es nicht mehr gibt?</summary>
    class function RootIsGone(const AStore: string): Boolean; static;
    /// <summary>Darf die Ablage AStore weg, wenn ihr Index zuletzt vor ALimitUtc geschrieben sein muss?</summary>
    class function IsAbandoned(const AStore: string; const ALimitUtc: TDateTime): Boolean; static;
    /// <summary>Löscht den Inhalt der Ablage AStore bis auf die Sperrdatei; False, wenn etwas übrig bleibt.</summary>
    class function Clear(const AStore: string): Boolean; static;
  public
    /// <summary>Hält in der Ablage AStore fest, dass sie zum Ordner ARoot auf seinem jetzigen Datenträger gehört, wenn
    /// es noch nicht dort steht. Der Aufrufer hält ihre Sperrdatei; Schreibfehler kommen als Ausnahme.</summary>
    class procedure NoteRoot(const AStore, ARoot: string); static;
    /// <summary>Löscht unter ABase die verlassenen Ablagen, deren Index zur Zeit ANowUtc älter ist, als Marken bei
    /// ADays Tagen Aufbewahrung bleiben. Ohne Aufbewahrungsgrenze (ADays 0) bleibt alles. Ergebnis: Zahl der gelöschten
    /// Ablagen.</summary>
    class function DeleteOld(const ABase: string; const ANowUtc: TDateTime; ADays: Integer): Integer; static;
    /// <summary>Wie DeleteOld; ein Fehler steht nur im Protokoll.</summary>
    class procedure TryDeleteOld(const ABase: string; const ANowUtc: TDateTime; ADays: Integer); static;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Retention;

const
  /// <summary>Name der fremden Ablagen im Protokoll.</summary>
  cKind = 'Verlassene Verläufe'; // german-ok Protokoll
  {$IFDEF MSWINDOWS}
  /// <summary>Hex-Stellen der Seriennummer eines Datenträgers.</summary>
  cSerialDigits = 8;
  {$ENDIF}

{ TAtlasLocalHistoryAbandoned }

class procedure TAtlasLocalHistoryAbandoned.NoteRoot(const AStore, ARoot: string);
var
  mFile, mVolume, mText: string;
begin
  mFile := IncludeTrailingPathDelimiter(AStore) + cRootName;
  mText := ARoot;
  mVolume := VolumeOf(ARoot);
  if mVolume <> '' then
  begin
    mText := mText + sLineBreak + mVolume;
  end;
  if Trim(TTextFiles.ReadQuietly(mFile)) <> mText then
  begin
    TAtlasDataFile.Write(mFile, mText);
  end;
end;

class function TAtlasLocalHistoryAbandoned.VolumeOf(const ARoot: string): string;
{$IFDEF MSWINDOWS}
var
  mDrive: string;
  mSerial, mLength, mFlags: DWORD;
{$ENDIF}
begin
  Result := '';
  {$IFDEF MSWINDOWS}
  mDrive := IncludeTrailingPathDelimiter(ExtractFileDrive(ARoot));
  if GetVolumeInformation(PChar(mDrive), nil, 0, @mSerial, mLength, mFlags, nil, 0) then
  begin
    Result := IntToHex(Int64(mSerial), cSerialDigits);
  end;
  {$ENDIF}
end;

class function TAtlasLocalHistoryAbandoned.RootIsGone(const AStore: string): Boolean;
var
  mLines: TArray<string>;
  mRoot: string;
begin
  mLines := TTextFiles.ReadQuietly(IncludeTrailingPathDelimiter(AStore) + cRootName).Split([#10]);
  mRoot := '';
  if mLines <> nil then
  begin
    mRoot := Trim(mLines[0]);
  end;
  Result := (mRoot <> '') and not DirectoryExists(mRoot) and
    DirectoryExists(IncludeTrailingPathDelimiter(ExtractFileDrive(mRoot))) and
    ((Length(mLines) < 2) or (Trim(mLines[1]) = VolumeOf(mRoot)));
end;

class function TAtlasLocalHistoryAbandoned.IsAbandoned(const AStore: string; const ALimitUtc: TDateTime): Boolean;
var
  mWritten: TDateTime;
begin
  // Erst das Alter: Die Frage nach einem Ordner im Netz kann dauern.
  Result := TTextFiles.LastWriteUtc(IncludeTrailingPathDelimiter(AStore) + cIndexName, mWritten) and
    (mWritten < ALimitUtc) and RootIsGone(AStore);
end;

class function TAtlasLocalHistoryAbandoned.Clear(const AStore: string): Boolean;
var
  mPath: string;
begin
  Result := True;
  for mPath in TDirectory.GetDirectories(AStore) do
  begin
    Result := TTextFiles.DeleteFolder(mPath) and Result;
  end;
  if not Result then
  begin
    // Index und Ordnername bleiben: Der nächste Lauf versucht es wieder.
    Exit;
  end;
  for mPath in TDirectory.GetFiles(AStore) do
  begin
    if not SameFileName(ExtractFileName(mPath), cLockName) then
    begin
      TTextFiles.DeleteQuietly(mPath);
      Result := Result and not FileExists(mPath);
    end;
  end;
end;

class function TAtlasLocalHistoryAbandoned.DeleteOld(const ABase: string; const ANowUtc: TDateTime;
  ADays: Integer): Integer;
var
  mStore, mLockFile, mError: string;
  mLimitUtc: TDateTime;
  mLock: TStream;
  mCleared: Boolean;
begin
  Result := 0;
  if (ADays <= 0) or not DirectoryExists(ABase) then
  begin
    Exit;
  end;
  mLimitUtc := ANowUtc - ADays * TAtlasLocalHistoryRetention.cMarkFactor;
  for mStore in TDirectory.GetDirectories(ABase) do
  begin
    mLockFile := IncludeTrailingPathDelimiter(mStore) + cLockName;
    if not IsAbandoned(mStore, mLimitUtc) or
      (TTextFiles.OpenExclusive(mLockFile, True, mLock, mError) <> TTextExclusiveOpen.Opened) then
    begin
      Continue;
    end;
    try
      // Unter der Sperre noch einmal gefragt: Eine andere IDE kann eben hineingeschrieben haben.
      mCleared := IsAbandoned(mStore, mLimitUtc) and Clear(mStore);
    finally
      mLock.Free;
    end;
    if mCleared then
    begin
      TTextFiles.DeleteQuietly(mLockFile);
      // Löscht nur einen leeren Ordner: Was eine andere IDE inzwischen neu begonnen hat, bleibt.
      RemoveDir(mStore);
      Inc(Result);
    end;
  end;
end;

class procedure TAtlasLocalHistoryAbandoned.TryDeleteOld(const ABase: string; const ANowUtc: TDateTime;
  ADays: Integer);
begin
  try
    DeleteOld(ABase, ANowUtc, ADays);
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cKind, E);
    end;
  end;
end;

end.
