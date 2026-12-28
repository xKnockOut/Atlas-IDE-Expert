unit Atlas.Plugin.Lsp.Contract.Tests;

// Werttypen des Lsp-Features: direkt und über die Aliase in Problems.Contract und Results.Model.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspContractTests = class
  public
    [Test]
    procedure ProblemFromJsonViaLspContract;
    [Test]
    procedure AliasesAreTheSameTypes;
    [Test]
    procedure SyntaxErrorsCannotBeSuppressed;
    /// <summary>atlasConfidence (#1119): erschlossen mit Grund; ohne Feld sicher.</summary>
    [Test]
    procedure ConfidenceFromJson;
    /// <summary>atlasAccess (#2994): Art je Verwendung; ohne Feld oder bei fremdem Namen None.</summary>
    [Test]
    procedure AccessFromJson;
    /// <summary>relatedInformation (#896): Stellen eines Unit-Zyklus.</summary>
    [Test]
    procedure RelatedFromJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Results.Model;

{ TLspContractTests }

procedure TLspContractTests.ProblemFromJsonViaLspContract;
var
  mJson: TJSONObject;
  mProblem: Atlas.Plugin.Lsp.Contract.TAtlasProblem;
begin
  mJson := TJSONObject.ParseJSONValue('{"range":{"start":{"line":2,"character":4},"end":{"line":2,' +
    '"character":9}},"severity":2,"code":"W1000","source":"Atlas","message":"Achtung"}') as TJSONObject;
  try
    mProblem := Atlas.Plugin.Lsp.Contract.TAtlasProblem.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual(2, mProblem.StartLine);
  Assert.AreEqual(9, mProblem.EndCharacter);
  Assert.AreEqual<Atlas.Plugin.Lsp.Contract.TAtlasProblemSeverity>(Atlas.Plugin.Lsp.Contract.TAtlasProblemSeverity.Warning,
    mProblem.Severity);
  Assert.AreEqual('Achtung (W1000)', mProblem.Caption);
end;

procedure TLspContractTests.AliasesAreTheSameTypes;
var
  mProblem: Atlas.Plugin.Problems.Contract.TAtlasProblem;
  mDirect: Atlas.Plugin.Lsp.Contract.TAtlasProblem;
  mItem: Atlas.Plugin.Results.Model.TAtlasHierarchyItem;
  mSymbol: Atlas.Plugin.Results.Model.TAtlasSymbol;
begin
  mDirect := Default(Atlas.Plugin.Lsp.Contract.TAtlasProblem);
  mDirect.Message := 'x';
  mDirect.Severity := Atlas.Plugin.Problems.Contract.TAtlasProblemSeverity.Hint;
  mProblem := mDirect;
  Assert.AreEqual('x', mProblem.Caption);
  Assert.AreEqual<Atlas.Plugin.Lsp.Contract.TAtlasProblemSeverity>(Atlas.Plugin.Lsp.Contract.TAtlasProblemSeverity.Hint,
    mProblem.Severity);
  mItem := Default(Atlas.Plugin.Lsp.Contract.TAtlasHierarchyItem);
  mItem.Name := 'Run';
  Assert.AreEqual('Run', mItem.Name);
  mSymbol := Default(Atlas.Plugin.Lsp.Contract.TAtlasSymbol);
  mSymbol.Kind := 12;
  Assert.AreEqual(12, mSymbol.Kind);
  Assert.IsTrue(TAtlasResults.IsCallHierarchy(Atlas.Plugin.Results.Model.TAtlasHierarchyDirection.Incoming));
end;

procedure TLspContractTests.SyntaxErrorsCannotBeSuppressed;
var
  mProblem: Atlas.Plugin.Lsp.Contract.TAtlasProblem;
begin
  mProblem := Default(Atlas.Plugin.Lsp.Contract.TAtlasProblem);
  mProblem.Code := 'empty-except';
  Assert.IsTrue(mProblem.CanSuppress);
  mProblem.Code := 'syntax';
  Assert.IsFalse(mProblem.CanSuppress);
  mProblem.Code := 'language-feature';
  Assert.IsFalse(mProblem.CanSuppress);
  mProblem.Code := '';
  Assert.IsFalse(mProblem.CanSuppress);
end;

procedure TLspContractTests.AccessFromJson;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas","atlasAccess":"write"}');
  try
    Assert.AreEqual(Ord(TAtlasAccess.Write), Ord(TAtlasAccesses.FromJson(mJson)));
  finally
    mJson.Free;
  end;
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas"}');
  try
    Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.FromJson(mJson)));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(Ord(TAtlasAccess.TypeRef), Ord(TAtlasAccesses.Parse('type')));
  Assert.AreEqual(Ord(TAtlasAccess.Address), Ord(TAtlasAccesses.Parse('Address')));
  Assert.AreEqual(Ord(TAtlasAccess.Unknown), Ord(TAtlasAccesses.Parse('unknown')));
  Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.Parse('später')));
  Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.FromJson(nil)));
end;

procedure TLspContractTests.ConfidenceFromJson;
var
  mJson: TJSONValue;
  mConfidence: TAtlasConfidence;
begin
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas","atlasConfidence":{"level":"inferred",' +
    '"reason":"interface","detail":"Aufruf über I.M"}}');
  try
    mConfidence := TAtlasConfidence.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(mConfidence.Inferred);
  Assert.AreEqual('interface', mConfidence.Reason);
  Assert.AreEqual('Aufruf über I.M', mConfidence.Explanation);
  mJson := TJSONObject.ParseJSONValue('{"atlasConfidence":{"level":"sure"}}');
  try
    mConfidence := TAtlasConfidence.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsFalse(mConfidence.Inferred);
  Assert.AreEqual('', mConfidence.Reason);
  // Ältere Server ohne Feld, und kein Objekt.
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas"}');
  try
    Assert.IsFalse(TAtlasConfidence.FromJson(mJson).Inferred);
  finally
    mJson.Free;
  end;
  Assert.IsFalse(TAtlasConfidence.FromJson(nil).Inferred);
end;

procedure TLspContractTests.RelatedFromJson;
var
  mJson: TJSONObject;
  mProblem: Atlas.Plugin.Lsp.Contract.TAtlasProblem;
begin
  mJson := TJSONObject.ParseJSONValue('{"range":{"start":{"line":3,"character":2},"end":{"line":3,"character":4}},' +
    '"severity":1,"code":"uses-cycle","source":"Atlas","message":"Zyklus","relatedInformation":[' +
    '{"location":{"uri":"file:///c%3A/p/B.pas","range":{"start":{"line":5,"character":2},"end":{"line":5,' +
    '"character":4}}},"message":"uC"},{"location":{"uri":"","range":{}},"message":"leer"},' +
    '{"location":{"uri":"file:///c%3A/p/C.pas","range":{"start":{"line":3,"character":2},"end":{"line":3,' +
    '"character":4}}},"message":"uA"}]}') as TJSONObject;
  try
    mProblem := Atlas.Plugin.Lsp.Contract.TAtlasProblem.FromJson(mJson);
  finally
    mJson.Free;
  end;
  // Einträge ohne URI fallen weg.
  Assert.AreEqual(2, Integer(Length(mProblem.Related)));
  Assert.AreEqual('uC', mProblem.Related[0].Message);
  Assert.AreEqual('file:///c%3A/p/B.pas', mProblem.Related[0].Uri);
  Assert.AreEqual(5, mProblem.Related[0].Line);
  Assert.AreEqual(2, mProblem.Related[0].Character);
  Assert.AreEqual('uA', mProblem.Related[1].Message);
  mProblem.Related := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspContractTests);

end.
