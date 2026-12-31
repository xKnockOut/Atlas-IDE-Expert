unit Atlas.IDE.Build.UnitSources.Hosting.Service.Tests;

// Dienst „Suchpfad-Doktor“ ohne Fenster: Eine Antwort nach dem Abmelden bleibt wirkungslos und wirft nicht
// (#4569), eine
// unlesbare Antwort und ein nicht startender Befehl werden gemeldet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesServiceTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerAfterUninstallIsDropped;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure MissingServerIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Providers.Logic,
  Atlas.IDE.Build.UnitSources.Hosting.Texts,
  Atlas.IDE.Build.UnitSources.Hosting.Service;

type
  /// <summary>Was der Dienst angefragt und gemeldet hat.</summary>
  TCalls = class
  public
    /// <summary>Rückruf der offenen Anfrage.</summary>
    Done: TProc<string>;
    /// <summary>Startet der Befehl?</summary>
    Starts: Boolean;
    /// <summary>Letzte Meldung.</summary>
    Message: string;
  end;

/// <summary>Meldet den Dienst mit den Diensten an, die in ACalls schreiben.</summary>
procedure Install(ACalls: TCalls);
var
  mServices: TAtlasUnitSourcesServices;
begin
  mServices := Default(TAtlasUnitSourcesServices);
  mServices.Logic := TAtlasUnitSourcesReader.Create;
  mServices.Run :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      ACalls.Done := ADone;
      Result := ACalls.Starts;
    end;
  mServices.Project :=
    function: string
    begin
      Result := 'C:\P\App.dproj';
    end;
  mServices.Message :=
    procedure(AText: string)
    begin
      ACalls.Message := AText;
    end;
  TAtlasIdeUnitSources.Install(mServices);
end;

/// <summary>Neue Aufzeichnung mit angemeldetem Dienst, dessen Anfrage schon läuft.</summary>
function Asked(AStarts: Boolean): TCalls;
begin
  Result := TCalls.Create;
  Result.Starts := AStarts;
  Install(Result);
  TAtlasIdeUnitSources.Execute;
end;

{ TAtlasUnitSourcesServiceTests }

procedure TAtlasUnitSourcesServiceTests.TearDown;
begin
  TAtlasIdeUnitSources.Uninstall;
end;

procedure TAtlasUnitSourcesServiceTests.AnswerAfterUninstallIsDropped;
var
  mCalls: TCalls;
begin
  mCalls := Asked(True);
  try
    TAtlasIdeUnitSources.Uninstall;
    mCalls.Done('{}');
    Assert.AreEqual('', mCalls.Message, 'keine Meldung nach dem Abmelden');
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesServiceTests.UnreadableAnswerIsReported;
var
  mCalls: TCalls;
begin
  mCalls := Asked(True);
  try
    mCalls.Done('');
    Assert.AreEqual(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesServiceTests.MissingServerIsReported;
var
  mCalls: TCalls;
begin
  mCalls := Asked(False);
  try
    Assert.AreEqual(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesServiceTests);

end.
