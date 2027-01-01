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
    [Test]
    procedure AnswerAfterCloseIsDropped;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure MissingServerIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.DialogCalls,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Providers.Logic,
  Atlas.IDE.Build.UnitSources.Hosting.Texts,
  Atlas.IDE.Build.UnitSources.Hosting.Service;

/// <summary>Erzeugt in ACalls den Dienst mit Diensten, die in ACalls schreiben.</summary>
procedure Install(ACalls: TAtlasDialogCalls);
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
  ACalls.Service := TAtlasUnitSourcesService.Create(mServices);
end;

{ TAtlasUnitSourcesServiceTests }

procedure TAtlasUnitSourcesServiceTests.AnswerAfterCloseIsDropped;
begin
  TAtlasDialogCalls.CheckSilentAfterClose(Install);
end;

procedure TAtlasUnitSourcesServiceTests.UnreadableAnswerIsReported;
var
  mCalls: TAtlasDialogCalls;
begin
  mCalls := TAtlasDialogCalls.Asked(Install, True);
  try
    mCalls.Done('');
    Assert.AreEqual(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesServiceTests.MissingServerIsReported;
var
  mCalls: TAtlasDialogCalls;
begin
  mCalls := TAtlasDialogCalls.Asked(Install, False);
  try
    Assert.AreEqual(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesServiceTests);

end.
