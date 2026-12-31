/// <summary>Tests der Umgebung des Moduls Tracker: Platte, Shell und Fenster bis zum Abmelden.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.Environment.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>TAtlasTrackerEnvironment.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerEnvironmentTests = class
  private
    /// <summary>Prüfling.</summary>
    FEnvironment: IAtlasTrackerSetup;
  public
    /// <summary>Umgebung ohne Anmeldung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Wer Platte und Shell hält, erreicht sie nach Install und nur bis Uninstall (Regel 3).</summary>
    [Test]
    procedure HeldAccessEndsWithUninstall;
    /// <summary>Es gibt keinen gemeinsamen Zustand: Eine zweite Umgebung bleibt leer.</summary>
    [Test]
    procedure EnvironmentsAreIndependent;
    /// <summary>Die Dienste bekommen die gesetzten Fenster; der Vorgabewert löst sie.</summary>
    [Test]
    procedure ServicesSeeTheWindows;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Providers.Environment,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles;

const
  cPage = 'https://example.com';

type
  /// <summary>Shell, die sich die letzte Seite merkt.</summary>
  TPageShell = class(TInterfacedObject, IAtlasTrackerShell)
  strict private
    /// <summary>Zuletzt geöffnet.</summary>
    FPage: string;
  public
    /// <inheritdoc/>
    function Open(const ATarget: string): Boolean;
    /// <inheritdoc/>
    function OpenFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Reveal(const AFileName: string): Boolean;
    /// <summary>Zuletzt geöffnet.</summary>
    property Page: string read FPage;
  end;

{ TPageShell }

function TPageShell.Open(const ATarget: string): Boolean;
begin
  FPage := ATarget;
  Result := True;
end;

function TPageShell.OpenFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TPageShell.Reveal(const AFileName: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerEnvironmentTests }

procedure TAtlasTrackerEnvironmentTests.Setup;
begin
  FEnvironment := TAtlasTrackerEnvironment.Create;
end;

procedure TAtlasTrackerEnvironmentTests.TearDown;
begin
  FEnvironment.UseWindows(Default(TAtlasTrackerWindows));
  FEnvironment.Uninstall;
  FEnvironment := nil;
end;

procedure TAtlasTrackerEnvironmentTests.HeldAccessEndsWithUninstall;
var
  mShell: TPageShell;
  mShellRef: IAtlasTrackerShell;
  mFiles: IAtlasTrackerFiles;
  mHeldFiles: IAtlasTrackerFiles;
  mHeldShell: IAtlasTrackerShell;
begin
  mHeldFiles := FEnvironment.Files;
  mHeldShell := FEnvironment.Shell;
  Assert.IsFalse(mHeldShell.Open(cPage), 'vor dem Anmelden');
  mShell := TPageShell.Create;
  mShellRef := mShell;
  mFiles := TAtlasTrackerLocalFiles.Create;
  FEnvironment.Install(mFiles, mShellRef);
  Assert.IsTrue(mHeldFiles.FileExists(ParamStr(0)));
  Assert.IsTrue(mHeldShell.Open(cPage));
  Assert.AreEqual(cPage, mShell.Page);
  FEnvironment.Uninstall;
  Assert.IsFalse(mHeldFiles.FileExists(ParamStr(0)), 'nach dem Abmelden');
  Assert.IsFalse(mHeldShell.Open(cPage), 'nach dem Abmelden');
end;

procedure TAtlasTrackerEnvironmentTests.EnvironmentsAreIndependent;
var
  mOther: IAtlasTrackerSetup;
  mFiles: IAtlasTrackerFiles;
begin
  mOther := TAtlasTrackerEnvironment.Create;
  mFiles := TAtlasTrackerLocalFiles.Create;
  FEnvironment.Install(mFiles, nil);
  Assert.IsFalse(mOther.Files.FileExists(ParamStr(0)));
end;

procedure TAtlasTrackerEnvironmentTests.ServicesSeeTheWindows;
var
  mWindows: TAtlasTrackerWindows;
  mViews: IAtlasTrackerViews;
begin
  mViews := FEnvironment.Views;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('Kasse.pas');
    end;
  FEnvironment.UseWindows(mWindows);
  Assert.IsTrue(Assigned(mViews.Services.UnsavedFiles));
  Assert.AreEqual('Kasse.pas', mViews.Services.UnsavedFiles()[0]);
  FEnvironment.UseWindows(Default(TAtlasTrackerWindows));
  Assert.IsFalse(Assigned(mViews.Services.UnsavedFiles));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerEnvironmentTests);

end.
