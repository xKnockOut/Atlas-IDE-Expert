unit Lsp.Adapters.ChangesCheck.Tests;

// Befehl atlas.server.checkChanges (#2585): Argumente lesen, Antwort und Fehler als JSON. Die Prüfung selbst ist
// nachgestellt; ihren Ablauf prüfen Core.ChangesCheck.Tests und Core.ChangesCheck.Run.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.JsonRpc.Contract;

type
  [TestFixture]
  TLspChangesCheckTests = class
  private
    FRequest: TChangesCheckRequest;
    FCancellation: IJsonRpcCancellationToken;
    FAnswer: TChangesCheckAnswer;
    /// <summary>Führt den Befehl mit dem JSON-Text AArguments aus; Antwort als JSON-Text.</summary>
    function Execute(const AArguments: string; const ACancellation: IJsonRpcCancellationToken = nil): string;
    /// <summary>Nachgestellte Prüfung: merkt sich die Anfrage und liefert FAnswer.</summary>
    function Check(const ARequest: TChangesCheckRequest; const ACancellation: IJsonRpcCancellationToken):
      TChangesCheckAnswer;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsEveryArgument;
    [Test]
    procedure MissingArgumentsHaveDefaults;
    /// <summary>Texte gelten für den ganzen Lauf und zählen nur in der ersten Anfrage.</summary>
    [Test]
    procedure TextsCountOnlyInTheFirstSlice;
    [Test]
    procedure BudgetIsLimited;
    /// <summary>Freigabe eines abgebrochenen Laufs (#4346).</summary>
    [Test]
    procedure ReadsRelease;
    [Test]
    procedure WithoutFolderTheArgumentsAreInvalid;
    [Test]
    procedure AnswersFilesAndFindings;
    [Test]
    procedure AnswersErrorsByName;
    [Test]
    procedure PassesTheCancellation;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Tests.CancelAfter,
  Atlas.Text.Json,
  Lsp.Adapters.ChangesCheck,
  Atlas.Common.Severity.Contract;

{ TLspChangesCheckTests }

procedure TLspChangesCheckTests.TearDown;
begin
  FRequest := Default(TChangesCheckRequest);
  FAnswer := Default(TChangesCheckAnswer);
  FCancellation := nil;
end;

function TLspChangesCheckTests.Check(const ARequest: TChangesCheckRequest;
  const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;
begin
  FRequest := ARequest;
  FCancellation := ACancellation;
  Result := FAnswer;
end;

function TLspChangesCheckTests.Execute(const AArguments: string;
  const ACancellation: IJsonRpcCancellationToken): string;
var
  mCommand: TLspChangesCheck;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mAnswer := nil;
  mArguments := TJsonRead.ParseArray(AArguments);
  mCommand := TLspChangesCheck.Create(
    function(const ARequest: TChangesCheckRequest; const AToken: IJsonRpcCancellationToken): TChangesCheckAnswer
    begin
      Result := Check(ARequest, AToken);
    end);
  try
    mAnswer := mCommand.Execute(mArguments, ACancellation);
    Result := mAnswer.ToJSON([]);
  finally
    mAnswer.Free;
    mCommand.Free;
    mArguments.Free;
  end;
end;

procedure TLspChangesCheckTests.ReadsEveryArgument;
begin
  Execute('[{"folder": "/Projekte/Kasse", "changedLines": true, "from": 0, "budgetMs": 300, "run": "alt", ' +
    '"texts": [{"file": "/Projekte/Kasse/A.pas", "text": "unit A;\n"}, {"file": "' +
    TDocumentUris.FromPath('/Projekte/Kasse/B.pas') + '", "text": ""}]}]');
  Assert.AreEqual('/Projekte/Kasse', FRequest.Folder);
  Assert.IsTrue(FRequest.ChangedLines);
  Assert.AreEqual(300, FRequest.BudgetMs);
  Assert.AreEqual('alt', FRequest.Run);
  Assert.AreEqual(2, Integer(Length(FRequest.Texts)));
  Assert.AreEqual('/Projekte/Kasse/A.pas', FRequest.Texts[0].FileName);
  Assert.AreEqual('unit A;'#10, FRequest.Texts[0].Text);
  Assert.AreEqual(TDocumentUris.ToPath(TDocumentUris.FromPath('/Projekte/Kasse/B.pas')), FRequest.Texts[1].FileName);
  Assert.AreEqual('', FRequest.Texts[1].Text);
end;

procedure TLspChangesCheckTests.MissingArgumentsHaveDefaults;
begin
  Execute('[{"folder": "/Projekte/Kasse"}]');
  Assert.IsFalse(FRequest.ChangedLines);
  Assert.AreEqual(0, FRequest.From);
  Assert.AreEqual(TLspChangesCheck.cDefaultBudgetMs, FRequest.BudgetMs);
  Assert.AreEqual('', FRequest.Run);
  Assert.AreEqual(0, Integer(Length(FRequest.Texts)));
end;

procedure TLspChangesCheckTests.TextsCountOnlyInTheFirstSlice;
begin
  Execute('[{"folder": "/K", "from": 3, "run": "7", "texts": [{"file": "/K/A.pas", "text": "x"}]}]');
  Assert.AreEqual(3, FRequest.From);
  Assert.AreEqual('7', FRequest.Run);
  Assert.AreEqual(0, Integer(Length(FRequest.Texts)));
end;

procedure TLspChangesCheckTests.BudgetIsLimited;
begin
  Execute('[{"folder": "/K", "budgetMs": 600000}]');
  Assert.AreEqual(TLspChangesCheck.cMaxBudgetMs, FRequest.BudgetMs);
  Execute('[{"folder": "/K", "budgetMs": -5, "from": -1}]');
  Assert.AreEqual(0, FRequest.BudgetMs);
  Assert.AreEqual(0, FRequest.From);
end;

procedure TLspChangesCheckTests.ReadsRelease;
begin
  Execute('[{"folder": "/K"}]');
  Assert.IsFalse(FRequest.Release, 'Vorgabe');
  Execute('[{"folder": "/K", "run": "7", "release": true, "texts": [{"file": "/K/A.pas", "text": "x"}]}]');
  Assert.IsTrue(FRequest.Release);
  Assert.AreEqual('7', FRequest.Run);
  Assert.AreEqual(0, Integer(Length(FRequest.Texts)));
end;

procedure TLspChangesCheckTests.WithoutFolderTheArgumentsAreInvalid;
const
  cInvalid: array[0..3] of string = ('[]', '["/K"]', '[{}]', '[{"folder": " "}]');
var
  mArguments: string;
  mCode: Integer;
begin
  for mArguments in cInvalid do
  begin
    mCode := 0;
    try
      Execute(mArguments);
    except
      on E: EJsonRpcError do
        mCode := E.Code;
    end;
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mCode, mArguments);
  end;
end;

procedure TLspChangesCheckTests.AnswersFilesAndFindings;
var
  mFinding: TRuleFinding;
begin
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'with-statement';
  mFinding.Severity := TRuleSeverity.Information;
  mFinding.Message := 'with "Größe"';
  mFinding.Range.StartPos.Line := 209;
  mFinding.Range.StartPos.Character := 2;
  mFinding.Range.EndPos.Line := 210;
  mFinding.Range.EndPos.Character := 20;
  FAnswer.Run := 'lauf';
  FAnswer.Vcs := THotspotVcsKind.Git;
  FAnswer.Root := '/K';
  FAnswer.Total := 5;
  FAnswer.From := 1;
  FAnswer.Next := 3;
  FAnswer.Widened := ['Kasse.dproj'];
  SetLength(FAnswer.Files, 2);
  FAnswer.Files[0].FileName := '/K/A.pas';
  FAnswer.Files[0].Kind := THotspotChangeKind.Renamed;
  FAnswer.Files[0].Checked := True;
  FAnswer.Files[0].Findings := [mFinding];
  FAnswer.Files[1].FileName := '/K/Weg.pas';
  FAnswer.Files[1].Kind := THotspotChangeKind.Deleted;
  Assert.AreEqual('{"run":"lauf","vcs":"git","root":"/K","total":5,"from":1,"next":3,"done":false,' +
    '"widened":["Kasse.dproj"],"files":[{"file":"/K/A.pas","kind":"renamed","checked":true,"findings":[' +
    '{"rule":"with-statement","severity":"info","line":209,"character":2,"endLine":210,"endCharacter":20,' +
    '"message":"with \"Größe\""}]},{"file":"/K/Weg.pas","kind":"deleted","checked":false,"findings":[]}]}',
    Execute('[{"folder": "/K", "from": 1, "run": "lauf"}]'));
  FAnswer := Default(TChangesCheckAnswer);
  FAnswer.Run := 'leer';
  FAnswer.Vcs := THotspotVcsKind.Svn;
  FAnswer.Done := True;
  Assert.AreEqual('{"run":"leer","vcs":"svn","root":"","total":0,"from":0,"next":0,"done":true,"widened":[],' +
    '"files":[]}', Execute('[{"folder": "/K"}]'));
  // Der Lauf ermittelt noch: keine Dateien, aber auch nicht fertig.
  FAnswer.Next := 1;
  FAnswer.Done := False;
  Assert.Contains(Execute('[{"folder": "/K"}]'), '"total":0,"from":0,"next":1,"done":false,');
end;

procedure TLspChangesCheckTests.AnswersErrorsByName;
const
  cNames: array[TChangesCheckError] of string = ('', 'noWorkingCopy', 'toolMissing', 'indexLoading', 'failed',
    'expired');
var
  mError: TChangesCheckError;
begin
  for mError := Succ(TChangesCheckError.None) to High(TChangesCheckError) do
  begin
    FAnswer := Default(TChangesCheckAnswer);
    FAnswer.Error := mError;
    FAnswer.Message := 'Grund';
    Assert.AreEqual('{"error":"' + cNames[mError] + '","message":"Grund"}', Execute('[{"folder": "/K"}]'));
  end;
end;

procedure TLspChangesCheckTests.PassesTheCancellation;
var
  mToken: IJsonRpcCancellationToken;
begin
  mToken := TCancelAfter.Create(1);
  Execute('[{"folder": "/K"}]', mToken);
  Assert.AreSame(mToken, FCancellation);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspChangesCheckTests);

end.
