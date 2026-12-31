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
    FEnvironment: IAtlasTrackerEnvironment;
  public
    /// <summary>Umgebung ohne Anmeldung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Platte und Shell gelten für jedes Exemplar und nur bis Uninstall (Regel 3).</summary>
    [Test]
    procedure InstalledUntilUninstall;
    /// <summary>Die Dienste bekommen die gesetzten Fenster; der Vorgabewert löst sie.</summary>
    [Test]
    procedure ServicesSeeTheWindows;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.Views,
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
  FEnvironment.Uninstall;
end;

procedure TAtlasTrackerEnvironmentTests.TearDown;
begin
  FEnvironment.UseWindows(Default(TAtlasTrackerWindows));
  FEnvironment.Uninstall;
  FEnvironment := nil;
end;

procedure TAtlasTrackerEnvironmentTests.InstalledUntilUninstall;
var
  mShell: TPageShell;
  mShellRef: IAtlasTrackerShell;
  mFiles: IAtlasTrackerFiles;
  mOther: IAtlasTrackerEnvironment;
begin
  mOther := TAtlasTrackerEnvironment.Create;
  Assert.IsFalse(mOther.OpenPage(cPage), 'vor dem Anmelden');
  mShell := TPageShell.Create;
  mShellRef := mShell;
  mFiles := TAtlasTrackerLocalFiles.Create;
  FEnvironment.Install(mFiles, mShellRef);
  Assert.IsTrue(mOther.Files.FileExists(ParamStr(0)));
  Assert.IsTrue(mOther.OpenPage(cPage));
  Assert.AreEqual(cPage, mShell.Page);
  FEnvironment.Uninstall;
  Assert.IsFalse(mOther.Files.FileExists(ParamStr(0)), 'nach dem Abmelden');
  Assert.IsFalse(mOther.OpenPage(cPage), 'nach dem Abmelden');
end;

procedure TAtlasTrackerEnvironmentTests.ServicesSeeTheWindows;
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('Kasse.pas');
    end;
  FEnvironment.UseWindows(mWindows);
  Assert.IsTrue(Assigned(TAtlasTrackerViews.Services.UnsavedFiles));
  Assert.AreEqual('Kasse.pas', TAtlasTrackerViews.Services.UnsavedFiles()[0]);
  FEnvironment.UseWindows(Default(TAtlasTrackerWindows));
  Assert.IsFalse(Assigned(TAtlasTrackerViews.Services.UnsavedFiles));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerEnvironmentTests);

end.
