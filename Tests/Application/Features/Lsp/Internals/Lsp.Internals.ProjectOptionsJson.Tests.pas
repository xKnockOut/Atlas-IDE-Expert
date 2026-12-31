/// <summary>Tests zum gemeinsamen JSON der Projektoptionen.</summary>
unit Lsp.Internals.ProjectOptionsJson.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectOptionsJsonTests = class
  public
    /// <summary>Die Projekte stehen in "projects" des ersten Arguments, das Objekt geht mit hinaus.</summary>
    [Test]
    procedure ProjectsComeFromTheFirstArgument;
    /// <summary>Ohne Projekt ist die Anfrage ungültig.</summary>
    [Test]
    procedure WithoutProjectsTheRequestIsInvalid;
    /// <summary>Eine nicht lesbare Projektdatei steht in der Fehlermeldung.</summary>
    [Test]
    procedure UnreadableFileIsNamed;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Text.Json,
  Lsp.Internals.ProjectOptionsJson;

function ReadNothing(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

{ TProjectOptionsJsonTests }

procedure TProjectOptionsJsonTests.ProjectsComeFromTheFirstArgument;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
  mProjects: TArray<string>;
begin
  mArguments := TJSONObject.ParseJSONValue('[{"projects": ["A.dproj", "B.dproj"], "withBase": true}]') as TJSONArray;
  try
    mProjects := TProjectOptionsJson.ProjectsOf(mArguments, mOptions);
    Assert.AreEqual('A.dproj B.dproj', string.Join(' ', mProjects));
    Assert.IsTrue(TJsonRead.Flag(mOptions, 'withBase'));
  finally
    mArguments.Free;
  end;
end;

procedure TProjectOptionsJsonTests.WithoutProjectsTheRequestIsInvalid;
begin
  Assert.WillRaise(
    procedure
    var
      mOptions: TJSONObject;
    begin
      TProjectOptionsJson.ProjectsOf(nil, mOptions);
    end, EJsonRpcError);
end;

procedure TProjectOptionsJsonTests.UnreadableFileIsNamed;
var
  mMessage: string;
begin
  mMessage := '';
  try
    TProjectOptionsJson.Infos(TArray<string>.Create('Fehlt.dproj'), False, ReadNothing);
  except
    on E: EJsonRpcError do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.Contains(mMessage, 'Fehlt.dproj');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectOptionsJsonTests);

end.
