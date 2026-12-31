/// <summary>Tests zu den Befehlen der Stückliste über die Befehlstabelle.</summary>
unit Lsp.Adapters.Sbom.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSbomTests = class
  public
    /// <summary>Ohne "background" läuft die Stückliste sofort; der Fehler des Hosts kommt als Fehler der
    /// Anfrage.</summary>
    [Test]
    procedure SbomAnswersAtOnce;
    /// <summary>Die Komponenten rechnen im Hintergrund: Die erste Antwort ist "pending".</summary>
    [Test]
    procedure ComponentsAnswerPendingFirst;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Text.Json,
  Lsp.Adapters.Commands,
  Lsp.Adapters.Sbom,
  Lsp.Contract.Sbom,
  Lsp.Internals.ProjectSbom,
  Lsp.Internals.SbomComponents;

function NotLoaded(const ARequest: TLspSbomRequest; out AResult: TLspSbomResult; out AError: string): Boolean;
begin
  AResult := Default(TLspSbomResult);
  AError := 'nicht geladen: ' + ARequest.Project;
  Result := False;
end;

function ReadNothing(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

/// <summary>Antwort von ACommand über die Befehlstabelle zu AArguments; der Aufrufer gibt sie frei.</summary>
function Answer(const ACommand, AArguments: string): TJSONValue;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
begin
  mFeature := TLspSbom.Create(NotLoaded, ReadNothing);
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  mCommands := TLspCommands.Create;
  try
    mFeature.RegisterCommands(mCommands);
    Result := mCommands.Execute(ACommand, mArguments);
  finally
    mCommands.Free;
    mArguments.Free;
  end;
end;

{ TLspSbomTests }

procedure TLspSbomTests.SbomAnswersAtOnce;
var
  mMessage: string;
begin
  mMessage := '';
  try
    Answer(TLspProjectSbom.cCommand, '[{"project": "Shop.dproj"}]').Free;
  except
    on E: EJsonRpcError do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.Contains(mMessage, 'nicht geladen');
end;

procedure TLspSbomTests.ComponentsAnswerPendingFirst;
var
  mAnswer: TJSONValue;
begin
  mAnswer := Answer(TLspSbomComponents.cCommand, '[{"project": "Shop.dproj"}]');
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer as TJSONObject, 'pending'));
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSbomTests);

end.
