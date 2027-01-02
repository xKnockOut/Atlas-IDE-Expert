/// <summary>Tests für die Dienste der IDE der KI-Assistenten: Projekt eines Build-Auftrags öffnen (#3932).</summary>
unit Atlas.IDE.Assistants.Access.Contract.Services.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Assistants.Access.Contract.Services;

type
  /// <summary>Tests von TAtlasAccessServices.OpenForBuild mit Diensten, die nur mitschreiben.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAccessServicesTests = class
  private
    /// <summary>Bisherige Aufrufe der IDE.</summary>
    FLog: string;
    /// <summary>Dienste, die jeden Aufruf in FLog festhalten.</summary>
    function Recording: TAtlasAccessServices;
  public
    /// <summary>Mitschrift leeren.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Mitschrift freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein gewöhnlicher Auftrag öffnet Projekt und Gruppe dauerhaft; danach ist nichts zu tun.</summary>
    [Test]
    procedure OrdinaryBuildKeepsProjectOpen;
    /// <summary>Ein vorübergehender Auftrag öffnet das Projekt nur für den Build und schließt es danach.</summary>
    [Test]
    procedure TemporaryBuildClosesProject;
    /// <summary>Kann die IDE nicht vorübergehend öffnen, öffnet der Auftrag das Projekt wie gewohnt.</summary>
    [Test]
    procedure TemporaryBuildWithoutServiceOpensNormally;
    /// <summary>Statusfeld entfernen heißt: gleiche Kennung, leerer Text.</summary>
    [Test]
    procedure ClearStatusSendsEmptyText;
    /// <summary>Ohne IDE (kein Dienst gesetzt) bleiben Meldung und Statusfeld still.</summary>
    [Test]
    procedure MissingServicesStaySilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Build.Contract.Requests;

/// <summary>Auftrag für das Projekt Alt der Gruppe Alle.</summary>
function RequestFor(ATemporary: Boolean): TAtlasBuildRequest;
begin
  Result := Default(TAtlasBuildRequest);
  Result.Project := 'Alt.dproj';
  Result.Group := 'Alle.groupproj';
  Result.Temporary := ATemporary;
end;

{ TAtlasAccessServicesTests }

procedure TAtlasAccessServicesTests.Setup;
begin
  FLog := '';
end;

procedure TAtlasAccessServicesTests.TearDown;
begin
  FLog := '';
end;

function TAtlasAccessServicesTests.Recording: TAtlasAccessServices;
begin
  Result := Default(TAtlasAccessServices);
  Result.OpenProject :=
    procedure(const AProject, AGroup: string)
    begin
      FLog := FLog + 'auf ' + AProject + ' in ' + AGroup + ';';
    end;
  Result.OpenTemporary :=
    function(const AProject: string): TProc
    begin
      FLog := FLog + 'kurz ' + AProject + ';';
      Result :=
        procedure
        begin
          FLog := FLog + 'zu;';
        end;
    end;
end;

procedure TAtlasAccessServicesTests.OrdinaryBuildKeepsProjectOpen;
var
  mClose: TProc;
begin
  mClose := Recording.OpenForBuild(RequestFor(False));
  Assert.IsFalse(Assigned(mClose));
  Assert.AreEqual('auf Alt.dproj in Alle.groupproj;', FLog);
end;

procedure TAtlasAccessServicesTests.TemporaryBuildClosesProject;
var
  mClose: TProc;
begin
  mClose := Recording.OpenForBuild(RequestFor(True));
  Assert.AreEqual('kurz Alt.dproj;', FLog);
  mClose();
  Assert.AreEqual('kurz Alt.dproj;zu;', FLog);
end;

procedure TAtlasAccessServicesTests.TemporaryBuildWithoutServiceOpensNormally;
var
  mServices: TAtlasAccessServices;
  mClose: TProc;
begin
  mServices := Recording;
  mServices.OpenTemporary := nil;
  mClose := mServices.OpenForBuild(RequestFor(True));
  Assert.IsFalse(Assigned(mClose));
  Assert.AreEqual('auf Alt.dproj in Alle.groupproj;', FLog);
end;

procedure TAtlasAccessServicesTests.ClearStatusSendsEmptyText;
var
  mServices: TAtlasAccessServices;
begin
  mServices := Recording;
  mServices.StatusItem :=
    procedure(const AExtra: TAtlasStatusExtra)
    begin
      FLog := FLog + AExtra.Id + '=' + AExtra.Text + ';';
    end;
  mServices.ClearStatus('assistants.pause');
  Assert.AreEqual('assistants.pause=;', FLog);
end;

procedure TAtlasAccessServicesTests.MissingServicesStaySilent;
var
  mServices: TAtlasAccessServices;
begin
  mServices := Recording;
  mServices.ClearStatus('assistants.pause');
  mServices.Say('verloren');
  Assert.AreEqual('', FLog);
  mServices.Message :=
    procedure(AText: string)
    begin
      FLog := FLog + AText;
    end;
  mServices.Say('angekommen');
  Assert.AreEqual('angekommen', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAccessServicesTests);

end.
