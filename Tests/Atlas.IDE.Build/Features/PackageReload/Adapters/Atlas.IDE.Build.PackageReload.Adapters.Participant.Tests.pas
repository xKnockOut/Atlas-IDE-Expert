unit Atlas.IDE.Build.PackageReload.Adapters.Participant.Tests;

// Teilnehmer „Design-Packages neu laden“ (#534), ohne IDE: wann er entladen und wieder laden lässt. Der Ablauf ist ein
// Double, das die Aufrufe aufzeichnet.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadParticipantTests = class
  private
    FWanted: Boolean;
    /// <summary>Ein Build des Benutzers, der ein Package erzeugt.</summary>
    function PackageBuild: TAtlasCompileProject;
    /// <summary>Aufrufe des Ablaufs, wenn AProject anläuft; der Teilnehmer bricht dabei nie ab.</summary>
    function CallsBefore(const AProject: TAtlasCompileProject): string;
  public
    /// <summary>Einstellung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Beim Build des Benutzers darf der Ablauf fragen, bei einem Auftrag nicht.</summary>
    [Test]
    procedure AsksOnlyForUserBuilds;
    /// <summary>Einstellung aus, Hintergrundlauf, Prüfung oder Programm: nichts wird entladen.</summary>
    [Test]
    procedure OtherCompilesUnloadNothing;
    /// <summary>Das Ende des Builds und ein Abbruch laden das Package wieder, auch bei ausgeschalteter
    /// Einstellung.</summary>
    [Test]
    procedure EndAndCancelReload;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.IDE.Build.PackageReload.Contract,
  Atlas.IDE.Build.PackageReload.Providers.View,
  Atlas.IDE.Build.PackageReload.Adapters.Participant;

type
  IFakeReload = interface(IAtlasPackageReload)
    ['{94E2D7A0-5C38-4B1F-8D66-F03B7A21C5E9}']
    /// <summary>Aufrufe als „before:Datei:Fragen;“ und „after:Datei:Erfolg;“.</summary>
    function Calls: string;
  end;

  /// <summary>Zeichnet die Aufrufe auf.</summary>
  TFakeReload = class(TInterfacedObject, IAtlasPackageReload, IFakeReload)
  private
    FCalls: string;
  public
    /// <inheritdoc/>
    procedure Before(const AOutputFile: string; AAsk: Boolean);
    /// <inheritdoc/>
    procedure After(const AOutputFile: string; ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    function Unloaded: Integer;
    /// <inheritdoc/>
    function Calls: string;
  end;

{ TFakeReload }

procedure TFakeReload.Before(const AOutputFile: string; AAsk: Boolean);
begin
  FCalls := FCalls + 'before:' + AOutputFile + ':' + BoolToStr(AAsk, True) + ';';
end;

procedure TFakeReload.After(const AOutputFile: string; ASucceeded: Boolean);
begin
  FCalls := FCalls + 'after:' + AOutputFile + ':' + BoolToStr(ASucceeded, True) + ';';
end;

procedure TFakeReload.Finish;
begin
  FCalls := FCalls + 'finish;';
end;

function TFakeReload.Unloaded: Integer;
begin
  Result := 0;
end;

function TFakeReload.Calls: string;
begin
  Result := FCalls;
end;

{ TAtlasPackageReloadParticipantTests }

procedure TAtlasPackageReloadParticipantTests.Setup;
begin
  FWanted := True;
end;

function TAtlasPackageReloadParticipantTests.PackageBuild: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.Kind := TAtlasCompileKind.Build;
  Result.OutputFile := 'Tools.bpl';
end;

function NewParticipant(const AReload: IAtlasPackageReload; AWanted: Boolean): IAtlasCompileParticipant;
var
  mLogic: IAtlasPackageReloadLogic;
begin
  mLogic := TAtlasPackageReloadView.Create;
  Result := TAtlasPackageReloadParticipant.Create(AReload, mLogic,
    function: Boolean
    begin
      Result := AWanted;
    end);
end;

function TAtlasPackageReloadParticipantTests.CallsBefore(const AProject: TAtlasCompileProject): string;
var
  mReload: IFakeReload;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
begin
  mReload := TFakeReload.Create;
  mParticipant := NewParticipant(mReload, FWanted);
  Assert.IsFalse(mParticipant.CancelCompile(AProject, mReason), 'bricht nie ab');
  Assert.AreEqual('', mReason);
  Result := mReload.Calls;
end;

procedure TAtlasPackageReloadParticipantTests.AsksOnlyForUserBuilds;
var
  mProject: TAtlasCompileProject;
begin
  mProject := PackageBuild;
  Assert.AreEqual('before:Tools.bpl:True;', CallsBefore(mProject));
  mProject.RequestedBy := 'mcp';
  Assert.AreEqual('before:Tools.bpl:False;', CallsBefore(mProject));
end;

procedure TAtlasPackageReloadParticipantTests.OtherCompilesUnloadNothing;
var
  mProject: TAtlasCompileProject;
begin
  mProject := PackageBuild;
  mProject.Background := True;
  Assert.AreEqual('', CallsBefore(mProject));
  mProject := PackageBuild;
  mProject.Kind := TAtlasCompileKind.Check;
  Assert.AreEqual('', CallsBefore(mProject));
  mProject := PackageBuild;
  mProject.OutputFile := 'App.exe';
  Assert.AreEqual('', CallsBefore(mProject));
  FWanted := False;
  Assert.AreEqual('', CallsBefore(PackageBuild));
end;

procedure TAtlasPackageReloadParticipantTests.EndAndCancelReload;
var
  mReload: IFakeReload;
  mParticipant: IAtlasCompileParticipant;
  mProject: TAtlasCompileProject;
begin
  mReload := TFakeReload.Create;
  mParticipant := NewParticipant(mReload, False);
  mProject := PackageBuild;
  mParticipant.ProjectFinished(mProject, True, 1);
  mParticipant.CompileCancelled(mProject, 'Grund');
  Assert.AreEqual('after:Tools.bpl:True;after:Tools.bpl:False;', mReload.Calls);
  mProject.OutputFile := 'App.exe';
  mParticipant.ProjectFinished(mProject, True, 1);
  Assert.AreEqual('after:Tools.bpl:True;after:Tools.bpl:False;', mReload.Calls);
end;

end.
