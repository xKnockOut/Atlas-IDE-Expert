unit Atlas.WinBase.Files.Tests;

// Tests für TAtlasSharedRead: lesen, ohne einen Schreiber oder das atomare
// Ersetzen durch einen anderen Prozess zu blockieren. Dazu TAtlasAtomicReplace.Keep:
// Was der alten Datei gehört (Rechte, Attribute, Erstellungszeit, benannte
// Datenströme), geht vor dem Ersetzen auf die Nachbardatei über;
// schreibgeschützte Dateien und Dateien mit weiteren Namen werden gemeldet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSharedReadTests = class
  private
    FDir: string;
    FFile: string;
    function OpenFor(AAccess: Cardinal): THandle;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsWholeFile;
    [Test]
    procedure ReadsEmptyFile;
    [Test]
    procedure MissingFileRaisesOpenError;
    /// <summary>Ein anderer hat die Datei zum Schreiben offen (die IDE beim Speichern).</summary>
    [Test]
    procedure ReadsWhileSomeoneWrites;
    /// <summary>Ein anderer hat die Datei zum Löschen offen, wie beim Ersetzen; TFile.ReadAllBytes scheitert
    /// daran, weil es Löschen nicht teilt.</summary>
    [Test]
    procedure ReadsWhileSomeoneReplaces;
    /// <summary>TryReadAllBytes: gelesen wie ReadAllBytes; fehlt oder gesperrt ohne Ausnahme False.</summary>
    [Test]
    procedure TryReadReportsWithoutException;
    /// <summary>OpenStream liest, während ein anderer schreibt, und lässt die Datei umbenennen (Logdatei, #4002).
    /// </summary>
    [Test]
    procedure StreamSharesWritingAndRenaming;
    /// <summary>OpenStream: ohne Datei nil; nach dem Freigeben ist die Datei wieder zu.</summary>
    [Test]
    procedure StreamIsNilWithoutFileAndClosesOnFree;
    /// <summary>Identify: neu geschrieben ändert die Schreibzeit, neu angelegt auch die Kennung (Logdatei, #4002).
    /// </summary>
    [Test]
    procedure IdentifyTellsRewrittenAndNewFiles;
    /// <summary>Look nennt Größe und Schreibzeit, auch wenn ein anderer die Datei ohne Freigabe offen hält.</summary>
    [Test]
    procedure LookWorksOnExclusivelyOpenedFile;
  end;

  [TestFixture]
  TAtlasAtomicReplaceKeepTests = class
  private
    FDir: string;
    FTarget: string;
    FSource: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Zieldatei ist nichts zu übertragen.</summary>
    [Test]
    procedure MissingTargetIsReplaceable;
    /// <summary>Dateiversion einer Programmdatei von Windows; leer ohne Datei.</summary>
    [Test]
    procedure FileVersionOfProgram;
    /// <summary>Schreibgeschützte Zieldatei wird gemeldet, die Nachbardatei bleibt unberührt.</summary>
    [Test]
    procedure ReadOnlyTargetIsReported;
    /// <summary>Zieldatei mit einem zweiten Namen (Hardlink) wird gemeldet.</summary>
    [Test]
    procedure HardLinkedTargetIsReported;
    /// <summary>Versteckt bleibt versteckt.</summary>
    [Test]
    procedure KeepsHiddenAttribute;
    /// <summary>Eigene Zugriffsrechte ohne Vererbung gehen auf die Nachbardatei über.</summary>
    [Test]
    procedure KeepsAccessRights;
    /// <summary>Benannte Datenströme gehen mit.</summary>
    [Test]
    procedure KeepsNamedStreams;
    /// <summary>Die Erstellungszeit der alten Datei gilt weiter.</summary>
    [Test]
    procedure KeepsCreationTime;
    /// <summary>Nach Keep ersetzt Replace wie sonst; die Datei am Ziel hat Rechte und Strom der alten.</summary>
    [Test]
    procedure ReplaceAfterKeepCarriesProperties;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.WinBase.Files;

const
  // Geschützte Rechte (ohne Vererbung): Vollzugriff für Jeder und SYSTEM.
  cOwnRights = 'D:P(A;;FA;;;WD)(A;;FA;;;SY)';
  cFileObject = 1;
  cDaclInformation = $00000004;
  cProtectedDaclInformation = $80000000;
  cSddlRevision = 1;
  cStream = ':atlas-test';

// Eigene Deklarationen, unabhängig von der Delphi-Version.
function NamedSecurityInfo(AName: PWideChar; AObjectType, AInformation: DWORD; AOwner, AGroup, ADacl,
  ASacl: PPointer; var ADescriptor: Pointer): DWORD; stdcall; external advapi32 name 'GetNamedSecurityInfoW';
function SetNamedSecurity(AName: PWideChar; AObjectType, AInformation: DWORD; AOwner, AGroup, ADacl,
  ASacl: Pointer): DWORD; stdcall; external advapi32 name 'SetNamedSecurityInfoW';
function DescriptorFromText(AText: PWideChar; ARevision: DWORD; var ADescriptor: Pointer; ASize: PDWORD): BOOL;
  stdcall; external advapi32 name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';
function DescriptorToText(ADescriptor: Pointer; ARevision, AInformation: DWORD; var AText: PWideChar;
  ALength: PDWORD): BOOL; stdcall; external advapi32 name 'ConvertSecurityDescriptorToStringSecurityDescriptorW';
function DescriptorDacl(ADescriptor: Pointer; var APresent: BOOL; var ADacl: Pointer; var ADefaulted: BOOL): BOOL;
  stdcall; external advapi32 name 'GetSecurityDescriptorDacl';

/// <summary>Zugriffsrechte (DACL) von AFileName als SDDL-Text; '' wenn nicht lesbar.</summary>
function RightsOf(const AFileName: string): string;
var
  mDescriptor, mDacl: Pointer;
  mText: PWideChar;
begin
  Result := '';
  mDescriptor := nil;
  mDacl := nil;
  if NamedSecurityInfo(PChar(AFileName), cFileObject, cDaclInformation, nil, nil, @mDacl, nil, mDescriptor) <>
    ERROR_SUCCESS then
  begin
    Exit;
  end;
  try
    mText := nil;
    if DescriptorToText(mDescriptor, cSddlRevision, cDaclInformation, mText, nil) then
    begin
      Result := mText;
      LocalFree(HLOCAL(mText));
    end;
  finally
    LocalFree(HLOCAL(mDescriptor));
  end;
end;

/// <summary>Setzt die Zugriffsrechte von AFileName auf cOwnRights; False, wenn es nicht ging.</summary>
function SetOwnRights(const AFileName: string): Boolean;
var
  mDescriptor, mDacl: Pointer;
  mPresent, mDefaulted: BOOL;
begin
  mDescriptor := nil;
  Result := DescriptorFromText(cOwnRights, cSddlRevision, mDescriptor, nil);
  if not Result then
  begin
    Exit;
  end;
  try
    mDacl := nil;
    mPresent := False;
    mDefaulted := False;
    Result := DescriptorDacl(mDescriptor, mPresent, mDacl, mDefaulted) and mPresent and
      (SetNamedSecurity(PChar(AFileName), cFileObject, cDaclInformation or cProtectedDaclInformation, nil, nil,
      mDacl, nil) = ERROR_SUCCESS);
  finally
    LocalFree(HLOCAL(mDescriptor));
  end;
end;

/// <summary>Schreibt ABytes nach AName, auch in einen benannten Strom (Datei:Strom), den TFile ablehnt.</summary>
procedure WriteRaw(const AName: string; const ABytes: TBytes);
var
  mHandle: THandle;
  mWritten: DWORD;
begin
  mHandle := CreateFile(PChar(AName), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, mHandle, SysErrorMessage(GetLastError));
  try
    Assert.IsTrue(WriteFile(mHandle, ABytes[0], Length(ABytes), mWritten, nil));
  finally
    CloseHandle(mHandle);
  end;
end;

/// <summary>Erstellungszeit von AFileName.</summary>
function CreatedOf(const AFileName: string): Int64;
var
  mData: TWin32FileAttributeData;
begin
  Result := 0;
  if GetFileAttributesEx(PChar(AFileName), GetFileExInfoStandard, @mData) then
  begin
    Result := (Int64(mData.ftCreationTime.dwHighDateTime) shl 32) or mData.ftCreationTime.dwLowDateTime;
  end;
end;

{ TAtlasAtomicReplaceKeepTests }

procedure TAtlasAtomicReplaceKeepTests.Setup;
begin
  FDir := TPath.Combine(TPath.GetTempPath, 'AtlasErsetzenBewahren' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FDir);
  FTarget := TPath.Combine(FDir, 'a.pas');
  FSource := TPath.Combine(FDir, 'a.pas.atlas-tmp');
  TFile.WriteAllBytes(FTarget, TBytes.Create($61));
  TFile.WriteAllBytes(FSource, TBytes.Create($6E, $65, $75));
end;

procedure TAtlasAtomicReplaceKeepTests.TearDown;
var
  mFile: string;
begin
  if TDirectory.Exists(FDir) then
  begin
    // Schreibgeschützte und versteckte Dateien ließen sich sonst nicht löschen.
    for mFile in TDirectory.GetFiles(FDir) do
    begin
      SetFileAttributes(PChar(mFile), FILE_ATTRIBUTE_NORMAL);
    end;
    TDirectory.Delete(FDir, True);
  end;
  FDir := '';
  FTarget := '';
  FSource := '';
end;

procedure TAtlasAtomicReplaceKeepTests.FileVersionOfProgram;
var
  mVersion: string;
begin
  mVersion := TAtlasFileVersion.Read(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\kernel32.dll'));
  Assert.AreEqual(4, Integer(Length(mVersion.Split(['.']))), mVersion);
  Assert.AreEqual('', TAtlasFileVersion.Read(TPath.Combine(FDir, 'fehlt.exe')));
  Assert.AreEqual('', TAtlasFileVersion.Read(FTarget), 'Datei ohne Versionsangaben');
end;

procedure TAtlasAtomicReplaceKeepTests.MissingTargetIsReplaceable;
begin
  Assert.AreEqual<TAtlasReplaceTarget>(TAtlasReplaceTarget.Replaceable,
    TAtlasAtomicReplace.Keep(FSource, TPath.Combine(FDir, 'fehlt.pas')));
end;

procedure TAtlasAtomicReplaceKeepTests.ReadOnlyTargetIsReported;
begin
  Assert.IsTrue(SetFileAttributes(PChar(FTarget), FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN));
  Assert.AreEqual<TAtlasReplaceTarget>(TAtlasReplaceTarget.ReadOnly, TAtlasAtomicReplace.Keep(FSource, FTarget));
  Assert.AreEqual<DWORD>(0, GetFileAttributes(PChar(FSource)) and FILE_ATTRIBUTE_HIDDEN, 'Nachbardatei unberührt');
end;

procedure TAtlasAtomicReplaceKeepTests.HardLinkedTargetIsReported;
begin
  Assert.IsTrue(CreateHardLink(PChar(TPath.Combine(FDir, 'b.pas')), PChar(FTarget), nil),
    SysErrorMessage(GetLastError));
  Assert.AreEqual<TAtlasReplaceTarget>(TAtlasReplaceTarget.Linked, TAtlasAtomicReplace.Keep(FSource, FTarget));
end;

procedure TAtlasAtomicReplaceKeepTests.KeepsHiddenAttribute;
begin
  Assert.IsTrue(SetFileAttributes(PChar(FTarget), FILE_ATTRIBUTE_HIDDEN));
  Assert.AreEqual<TAtlasReplaceTarget>(TAtlasReplaceTarget.Replaceable,
    TAtlasAtomicReplace.Keep(FSource, FTarget));
  Assert.AreNotEqual<DWORD>(0, GetFileAttributes(PChar(FSource)) and FILE_ATTRIBUTE_HIDDEN, 'versteckt');
end;

procedure TAtlasAtomicReplaceKeepTests.KeepsAccessRights;
var
  mRights: string;
begin
  Assert.IsTrue(SetOwnRights(FTarget), 'eigene Rechte gesetzt');
  mRights := RightsOf(FTarget);
  Assert.AreNotEqual('', mRights);
  Assert.AreNotEqual(mRights, RightsOf(FSource), 'die neue Datei erbt zunächst vom Ordner');
  TAtlasAtomicReplace.Keep(FSource, FTarget);
  Assert.AreEqual(mRights, RightsOf(FSource), 'Rechte der alten Datei');
  mRights := '';
end;

procedure TAtlasAtomicReplaceKeepTests.KeepsNamedStreams;
var
  mBytes: TBytes;
begin
  WriteRaw(FTarget + cStream, TBytes.Create($31, $32, $33));
  TAtlasAtomicReplace.Keep(FSource, FTarget);
  Assert.IsTrue(TAtlasSharedRead.TryReadAllBytes(FSource + cStream, mBytes), 'Strom an der Nachbardatei');
  Assert.AreEqual(3, Integer(Length(mBytes)));
  Assert.AreEqual(Integer($33), Integer(mBytes[2]));
  Assert.AreEqual(3, Integer(Length(TFile.ReadAllBytes(FSource))), 'Inhalt der Nachbardatei unverändert');
  mBytes := nil;
end;

procedure TAtlasAtomicReplaceKeepTests.KeepsCreationTime;
var
  mHandle: THandle;
  mOld: TFileTime;
begin
  // Erstellungszeit der alten Datei auf einen festen früheren Zeitpunkt (1.1.2001).
  mOld.dwLowDateTime := 0;
  mOld.dwHighDateTime := $01C07385;
  mHandle := CreateFile(PChar(FTarget), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, mHandle, SysErrorMessage(GetLastError));
  try
    Assert.IsTrue(SetFileTime(mHandle, @mOld, nil, nil));
  finally
    CloseHandle(mHandle);
  end;
  Assert.AreNotEqual<Int64>(CreatedOf(FTarget), CreatedOf(FSource));
  TAtlasAtomicReplace.Keep(FSource, FTarget);
  Assert.AreEqual<Int64>(CreatedOf(FTarget), CreatedOf(FSource));
end;

procedure TAtlasAtomicReplaceKeepTests.ReplaceAfterKeepCarriesProperties;
var
  mRights: string;
  mError: Cardinal;
  mBytes: TBytes;
begin
  Assert.IsTrue(SetOwnRights(FTarget));
  WriteRaw(FTarget + cStream, TBytes.Create($31));
  Assert.IsTrue(SetFileAttributes(PChar(FTarget), FILE_ATTRIBUTE_HIDDEN));
  mRights := RightsOf(FTarget);
  Assert.AreEqual<TAtlasReplaceTarget>(TAtlasReplaceTarget.Replaceable,
    TAtlasAtomicReplace.Keep(FSource, FTarget));
  Assert.IsTrue(TAtlasAtomicReplace.Replace(FSource, FTarget, mError), SysErrorMessage(mError));
  Assert.IsFalse(TFile.Exists(FSource), 'Nachbardatei ist umbenannt');
  Assert.IsTrue(TAtlasSharedRead.TryReadAllBytes(FTarget, mBytes));
  Assert.AreEqual(3, Integer(Length(mBytes)), 'neuer Inhalt');
  Assert.AreEqual(mRights, RightsOf(FTarget), 'Rechte');
  Assert.IsTrue(TAtlasSharedRead.TryReadAllBytes(FTarget + cStream, mBytes), 'Strom');
  Assert.AreNotEqual<DWORD>(0, GetFileAttributes(PChar(FTarget)) and FILE_ATTRIBUTE_HIDDEN, 'versteckt');
  mRights := '';
  mBytes := nil;
end;

{ TAtlasSharedReadTests }

function TAtlasSharedReadTests.OpenFor(AAccess: Cardinal): THandle;
begin
  Result := CreateFile(PChar(FFile), AAccess, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, Result, SysErrorMessage(GetLastError));
end;

procedure TAtlasSharedReadTests.Setup;
begin
  FDir := TPath.Combine(TPath.GetTempPath, 'AtlasGeteiltLesen' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FDir);
  FFile := TPath.Combine(FDir, 'settings.json');
  TFile.WriteAllBytes(FFile, TBytes.Create($7B, $7D));
end;

procedure TAtlasSharedReadTests.TearDown;
begin
  if TDirectory.Exists(FDir) then
  begin
    TDirectory.Delete(FDir, True);
  end;
  FDir := '';
  FFile := '';
end;

procedure TAtlasSharedReadTests.ReadsWholeFile;
var
  mBytes: TBytes;
begin
  mBytes := TAtlasSharedRead.ReadAllBytes(FFile);
  Assert.AreEqual(2, Integer(Length(mBytes)));
  Assert.AreEqual(Integer($7B), Integer(mBytes[0]));
  Assert.AreEqual(Integer($7D), Integer(mBytes[1]));
end;

procedure TAtlasSharedReadTests.ReadsEmptyFile;
begin
  TFile.WriteAllBytes(FFile, nil);
  Assert.AreEqual(0, Integer(Length(TAtlasSharedRead.ReadAllBytes(FFile))));
end;

procedure TAtlasSharedReadTests.MissingFileRaisesOpenError;
begin
  Assert.WillRaise(
    procedure
    begin
      TAtlasSharedRead.ReadAllBytes(TPath.Combine(FDir, 'fehlt.json'));
    end, EFOpenError);
end;

procedure TAtlasSharedReadTests.ReadsWhileSomeoneWrites;
var
  mHandle: THandle;
begin
  mHandle := OpenFor(GENERIC_READ or GENERIC_WRITE);
  try
    Assert.AreEqual(2, Integer(Length(TAtlasSharedRead.ReadAllBytes(FFile))));
  finally
    CloseHandle(mHandle);
  end;
end;

procedure TAtlasSharedReadTests.ReadsWhileSomeoneReplaces;
var
  mHandle: THandle;
begin
  mHandle := OpenFor(_DELETE or SYNCHRONIZE);
  try
    Assert.AreEqual(2, Integer(Length(TAtlasSharedRead.ReadAllBytes(FFile))));
    // Gegenprobe: So liest die RTL. Delphi meldet EInOutError, FPC EFOpenError.
    Assert.WillRaiseAny( // lsp-ignore: dunitx-willraise-any -- RTL: EInOutError (Delphi), EFOpenError (FPC)
      procedure
      begin
        TFile.ReadAllBytes(FFile);
      end);
  finally
    CloseHandle(mHandle);
  end;
end;

procedure TAtlasSharedReadTests.TryReadReportsWithoutException;
var
  mBytes: TBytes;
  mHandle: THandle;
begin
  Assert.IsTrue(TAtlasSharedRead.TryReadAllBytes(FFile, mBytes));
  Assert.AreEqual(2, Integer(Length(mBytes)));
  Assert.IsFalse(TAtlasSharedRead.TryReadAllBytes(TPath.Combine(FDir, 'fehlt.json'), mBytes), 'fehlt');
  Assert.AreEqual(0, Integer(Length(mBytes)), 'fehlt: leer');
  // Gesperrt: Ein anderer hat die Datei ohne Freigabe offen (wie der Compiler beim Schreiben).
  mHandle := CreateFile(PChar(FFile), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, mHandle, SysErrorMessage(GetLastError));
  try
    Assert.IsFalse(TAtlasSharedRead.TryReadAllBytes(FFile, mBytes), 'gesperrt');
  finally
    CloseHandle(mHandle);
  end;
  mBytes := nil;
end;

procedure TAtlasSharedReadTests.StreamSharesWritingAndRenaming;
var
  mHandle: THandle;
  mStream: TStream;
  mByte: Byte;
begin
  mHandle := OpenFor(GENERIC_READ or GENERIC_WRITE);
  try
    mStream := TAtlasSharedRead.OpenStream(FFile);
    try
      Assert.IsNotNull(mStream);
      Assert.AreEqual<Int64>(2, mStream.Size);
      mStream.Position := 1;
      Assert.AreEqual(1, Integer(mStream.Read(mByte, 1)));
      Assert.AreEqual(Integer($7D), Integer(mByte));
    finally
      mStream.Free;
    end;
  finally
    CloseHandle(mHandle);
  end;
  mStream := TAtlasSharedRead.OpenStream(FFile);
  try
    Assert.IsTrue(RenameFile(FFile, FFile + '.1'), 'Rotation bei offenem Leser');
  finally
    mStream.Free;
  end;
end;

procedure TAtlasSharedReadTests.StreamIsNilWithoutFileAndClosesOnFree;
var
  mHandle: THandle;
begin
  Assert.IsNull(TAtlasSharedRead.OpenStream(TPath.Combine(FDir, 'fehlt.log')));
  TAtlasSharedRead.OpenStream(FFile).Free;
  mHandle := CreateFile(PChar(FFile), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, mHandle, 'ohne Freigabe zu öffnen: niemand hat sie mehr offen');
  CloseHandle(mHandle);
end;

/// <summary>Kennung und Schreibzeit von AFileName.</summary>
procedure IdentifyFile(const AFileName: string; out AFileId, AWritten: UInt64);
var
  mStream: TStream;
begin
  mStream := TAtlasSharedRead.OpenStream(AFileName);
  try
    TAtlasSharedRead.Identify(mStream, AFileId, AWritten);
  finally
    mStream.Free;
  end;
end;

procedure TAtlasSharedReadTests.LookWorksOnExclusivelyOpenedFile;
var
  mHandle: THandle;
  mSize: Int64;
  mFileId, mWritten, mLooked: UInt64;
begin
  IdentifyFile(FFile, mFileId, mWritten);
  mHandle := CreateFile(PChar(FFile), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  try
    Assert.AreNotEqual<THandle>(INVALID_HANDLE_VALUE, mHandle, 'ohne Freigabe geöffnet');
    Assert.IsNull(TAtlasSharedRead.OpenStream(FFile), 'nicht zu öffnen');
    Assert.IsTrue(TAtlasSharedRead.Look(FFile, mSize, mLooked));
    Assert.AreEqual<Int64>(2, mSize);
    Assert.IsTrue(mWritten = mLooked, 'dieselbe Zeit wie Identify');
  finally
    CloseHandle(mHandle);
  end;
  Assert.IsFalse(TAtlasSharedRead.Look(TPath.Combine(FDir, 'fehlt.log'), mSize, mLooked), 'fehlt');
  Assert.IsFalse(TAtlasSharedRead.Look(FDir, mSize, mLooked), 'Ordner');
end;

procedure TAtlasSharedReadTests.IdentifyTellsRewrittenAndNewFiles;
var
  mFileId, mSameId, mOtherId, mWritten, mLater: UInt64;
begin
  TFile.SetLastWriteTime(FFile, EncodeDate(2020, 1, 2));
  IdentifyFile(FFile, mFileId, mWritten);
  Assert.IsTrue(mFileId <> 0, 'Kennung');
  TFile.WriteAllText(FFile, '{}');
  IdentifyFile(FFile, mSameId, mLater);
  Assert.IsTrue(mSameId = mFileId, 'an Ort und Stelle geschrieben: dieselbe Datei');
  Assert.IsTrue(mLater > mWritten, 'später geschrieben');
  // Die alte Datei bleibt daneben: Ihre Kennung ist nicht frei.
  Assert.IsTrue(RenameFile(FFile, FFile + '.1'));
  TFile.WriteAllText(FFile, '{}');
  IdentifyFile(FFile, mOtherId, mLater);
  Assert.IsTrue(mOtherId <> mFileId, 'neu angelegt');
  TAtlasSharedRead.Identify(nil, mFileId, mWritten);
  Assert.IsTrue((mFileId = 0) and (mWritten = 0), 'ohne Datei');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSharedReadTests);
  TDUnitX.RegisterTestFixture(TAtlasAtomicReplaceKeepTests);

end.
