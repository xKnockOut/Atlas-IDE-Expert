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
    procedure AliasesAreTheSameTypes;
    [Test]
    procedure SyntaxErrorsCannotBeSuppressed;
    /// <summary>atlasConfidence (#1119): erschlossen mit Grund; ohne Feld sicher.</summary>
    [Test]
    procedure ConfidenceFromJson;
    /// <summary>atlasAccess (#2994): Art je Verwendung; ohne Feld oder bei fremdem Namen None.</summary>
    [Test]
    procedure AccessFromJson;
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

initialization
  TDUnitX.RegisterTestFixture(TLspContractTests);

end.
