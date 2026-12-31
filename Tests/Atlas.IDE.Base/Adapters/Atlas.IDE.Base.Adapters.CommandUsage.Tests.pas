unit Atlas.IDE.Base.Adapters.CommandUsage.Tests;

// Zählung der Befehle für die Module: laufende Zählung, Abschnitte mit und ohne Sitzung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasCommandUsageAccessTests = class
  public
    /// <summary>Aufrufe insgesamt und der letzte; unbekannte Befehle 0.</summary>
    [Test]
    procedure UsesOfReadsRunningCounts;
    [Test]
    procedure WithoutSessionNothingCounts;
    /// <summary>Mit Sitzung schreibt der Abschnitt nur in die Zählung, gespeichert wird nach ANow.</summary>
    [Test]
    procedure SectionOfSessionSavesNowOrLater;
    /// <summary>Ohne Sitzung liegt der Abschnitt sofort in der Datei, der Rest bleibt.</summary>
    [Test]
    procedure SectionWithoutSessionGoesToFile;
    [Test]
    procedure PassesOtherCalls;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Commands.Usage,
  Atlas.IDE.Base.Foundation.CommandUsage,
  Atlas.IDE.Base.Adapters.CommandUsage;

const
  cSection = 'discover';

/// <summary>Zugriff auf AUsage (nil = keine Sitzung) mit Dateien in AFolder; Aufrufe stehen in ALog.</summary>
function NewAccess(AUsage: TAtlasCommandUsage; const AFolder: string; const ALog: TProc<string>): IAtlasCommandUsage;
var
  mHooks: TAtlasCommandUsageHooks;
begin
  mHooks.Usage :=
    function: TAtlasCommandUsage
    begin
      Result := AUsage;
    end;
  mHooks.SaveNow :=
    procedure
    begin
      ALog('jetzt;');
    end;
  mHooks.SaveLater :=
    procedure
    begin
      ALog('später;');
    end;
  mHooks.ResetCounts :=
    procedure
    begin
      ALog('null;');
    end;
  mHooks.KeyOnlyText :=
    function(const AId: string; out AKeyText: string): Boolean
    begin
      Result := AId = 'Atlas.Palette';
      AKeyText := 'F9';
    end;
  mHooks.TipsFolder :=
    function: string
    begin
      Result := 'Ordner';
    end;
  mHooks.TipsFile :=
    function: string
    begin
      Result := TAtlasCommandUsage.DefaultFile(AFolder);
    end;
  mHooks.UsageFile :=
    function: string
    begin
      Result := TAtlasCommandUsage.DefaultUsageFile(AFolder);
    end;
  Result := TAtlasIdeCommandUsageAccess.Create(mHooks);
end;

/// <summary>Protokoll, das nichts festhält.</summary>
procedure Ignore(AText: string);
begin
  // Diese Tests prüfen nur den Rückgabewert.
end;

{ TAtlasCommandUsageAccessTests }

procedure TAtlasCommandUsageAccessTests.UsesOfReadsRunningCounts;
var
  mUsage: TAtlasCommandUsage;
  mAccess: IAtlasCommandUsage;
  mLast, mMoment: TDateTime;
begin
  mMoment := EncodeDate(2026, 10, 3);
  mUsage := TAtlasCommandUsage.Create;
  try
    mUsage.Count('A', TAtlasCommandInput.Mouse, mMoment - 1);
    mUsage.Count('A', TAtlasCommandInput.Keyboard, mMoment);
    mAccess := NewAccess(mUsage, '', Ignore);
    Assert.IsTrue(mAccess.Available);
    Assert.AreEqual(2, mAccess.UsesOf('A', mLast));
    Assert.AreEqual(Double(mMoment), Double(mLast), 0.0001);
    Assert.AreEqual(0, mAccess.UsesOf('B', mLast));
    Assert.AreEqual(Double(0), Double(mLast), 0.0001);
    mAccess := nil;
  finally
    mUsage.Free;
  end;
end;

procedure TAtlasCommandUsageAccessTests.WithoutSessionNothingCounts;
var
  mAccess: IAtlasCommandUsage;
  mLast: TDateTime;
begin
  mAccess := NewAccess(nil, '', Ignore);
  Assert.IsFalse(mAccess.Available);
  mLast := 5;
  Assert.AreEqual(0, mAccess.UsesOf('A', mLast));
  Assert.AreEqual(Double(0), Double(mLast), 0.0001);
end;

procedure TAtlasCommandUsageAccessTests.SectionOfSessionSavesNowOrLater;
var
  mUsage: TAtlasCommandUsage;
  mAccess: IAtlasCommandUsage;
  mLog: string;
begin
  mUsage := TAtlasCommandUsage.Create;
  try
    mAccess := NewAccess(mUsage, '',
      procedure(AText: string)
      begin
        mLog := mLog + AText;
      end);
    mAccess.SetSection(cSection, '{"last":"a"}', False);
    Assert.AreEqual('später;', mLog);
    mAccess.SetSection(cSection, '{"last":"b"}', True);
    Assert.AreEqual('später;jetzt;', mLog);
    Assert.Contains(mAccess.Section(cSection), '"b"');
    Assert.AreEqual(mUsage.Section(cSection), mAccess.Section(cSection));
    mAccess := nil;
  finally
    mUsage.Free;
  end;
end;

procedure TAtlasCommandUsageAccessTests.SectionWithoutSessionGoesToFile;
var
  mAccess: IAtlasCommandUsage;
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCommandUsage-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(mFolder);
  try
    mAccess := NewAccess(nil, mFolder, Ignore);
    Assert.AreEqual('', mAccess.Section(cSection), 'noch keine Datei');
    mAccess.SetSection('other', '{"x":1}', False);
    mAccess.SetSection(cSection, '{"last":"a"}', False);
    // Neuer Zugriff: Der Stand kommt aus der Datei.
    mAccess := NewAccess(nil, mFolder, Ignore);
    Assert.Contains(mAccess.Section(cSection), '"a"');
    Assert.Contains(mAccess.Section('other'), '"x"');
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TAtlasCommandUsageAccessTests.PassesOtherCalls;
var
  mAccess: IAtlasCommandUsage;
  mLog, mKey: string;
begin
  mAccess := NewAccess(nil, '',
    procedure(AText: string)
    begin
      mLog := mLog + AText;
    end);
  mAccess.ResetCounts;
  Assert.AreEqual('null;', mLog);
  Assert.IsTrue(mAccess.KeyOnlyText('Atlas.Palette', mKey));
  Assert.AreEqual('F9', mKey);
  Assert.IsFalse(mAccess.KeyOnlyText('Atlas.X', mKey));
  Assert.AreEqual('Ordner', mAccess.TipsFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommandUsageAccessTests);

end.
