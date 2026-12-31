unit Mcp.Internals.ReferenceReport.Tests;

// Tests für die Ausgabe von find_references (#2994): Gruppen nach Art, Filter access und unit, Grenze je Gruppe,
// JSON und die Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References;

type
  [TestFixture]
  TMcpReferenceReportTests = class
  private
    FFound: TArray<TReferenceLocation>;
    FSymbol: TSymbolLocation;
    procedure Add(const AFileName: string; ALine: Integer; AAccess: TIndexAccess);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GroupsWritesFirst;
    [Test]
    procedure AccessFilterNamesTheRest;
    [Test]
    procedure UnitFilterKeepsMatchingFiles;
    [Test]
    procedure LimitAppliesPerGroup;
    [Test]
    procedure JsonCarriesAccessPerHit;
    [Test]
    procedure ParsesArguments;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.ReferenceConfidence,
  System.StrUtils,
  Atlas.Common.Index.Accesses,
  Mcp.Contract.Errors,
  Mcp.Internals.ReferenceReport;

function LineText(const AFileName: string; ALine: Integer): string;
begin
  Result := Format('Zeile %d', [ALine + 1]);
end;

/// <summary>Namen der Arten in AAccesses, kommagetrennt in Reihenfolge des Typs.</summary>
function AccessNames(const AAccesses: TIndexAccessSet): string;
var
  mAccess: TIndexAccess;
begin
  Result := '';
  for mAccess := Low(TIndexAccess) to High(TIndexAccess) do
  begin
    if mAccess in AAccesses then
    begin
      Result := Result + IfThen(Result <> '', ',') + TIndexAccesses.Name(mAccess);
    end;
  end;
end;

procedure TMcpReferenceReportTests.Setup;
begin
  FFound := nil;
  FSymbol := Default(TSymbolLocation);
  FSymbol.FileName := 'C:\P\Index.Contract.pas';
  FSymbol.Symbol.Name := 'UsagesOffloaded';
  FSymbol.Symbol.Container := 'TUnitIndex';
  FSymbol.Symbol.SelectionRange := TTextRange.Create(TTextPosition.Create(223, 4), TTextPosition.Create(223, 19));
end;

procedure TMcpReferenceReportTests.TearDown;
begin
  FFound := nil;
  FSymbol := Default(TSymbolLocation);
end;

procedure TMcpReferenceReportTests.Add(const AFileName: string; ALine: Integer; AAccess: TIndexAccess);
var
  mLocation: TReferenceLocation;
begin
  mLocation := Default(TReferenceLocation);
  mLocation.FileName := AFileName;
  mLocation.Range := TTextRange.Create(TTextPosition.Create(ALine - 1, 2), TTextPosition.Create(ALine - 1, 17));
  mLocation.Confidence := TReferenceConfidence.Sure;
  mLocation.Access := AAccess;
  FFound := FFound + [mLocation];
end;

procedure TMcpReferenceReportTests.GroupsWritesFirst;
var
  mText: string;
begin
  Add('C:\P\Index.Usages.pas', 103, TIndexAccess.Read);
  Add('C:\P\Index.Memory.pas', 235, TIndexAccess.Write);
  Add('C:\P\Index.Cache.pas', 940, TIndexAccess.Write);
  mText := TMcpReferenceReport.Report(FFound, FSymbol, TMcpReferenceRequest.Named('UsagesOffloaded'), LineText, '');
  Assert.AreEqual(
    '3 Verwendungen von TUnitIndex.UsagesOffloaded (C:\P\Index.Contract.pas:224), 3 sicher, 0 erschlossen:'#13#10 +
    'Schreibend (2):'#13#10 +
    '  C:\P\Index.Memory.pas:235: Zeile 235'#13#10 +
    '  C:\P\Index.Cache.pas:940: Zeile 940'#13#10 +
    'Lesend (1):'#13#10 +
    '  C:\P\Index.Usages.pas:103: Zeile 103', mText.Replace(#13#10, #10).Replace(#10, #13#10));
end;

procedure TMcpReferenceReportTests.AccessFilterNamesTheRest;
var
  mRequest: TMcpReferenceRequest;
  mText: string;
begin
  Add('C:\P\A.pas', 1, TIndexAccess.Read);
  Add('C:\P\A.pas', 2, TIndexAccess.Read);
  Add('C:\P\B.pas', 3, TIndexAccess.Write);
  Add('C:\P\C.pas', 4, TIndexAccess.Call);
  mRequest := TMcpReferenceRequest.Named('X');
  mRequest.Accesses := [TIndexAccess.Write];
  mText := TMcpReferenceReport.Report(FFound, FSymbol, mRequest, LineText, '');
  Assert.IsTrue(mText.Contains('Schreibend (1):'), mText);
  Assert.IsTrue(mText.Contains('C:\P\B.pas:3: Zeile 3'), mText);
  Assert.IsFalse(mText.Contains('C:\P\A.pas'), mText);
  Assert.IsTrue(mText.Contains('Weitere: 1 mit access "call", 2 mit access "read"'), mText);
end;

procedure TMcpReferenceReportTests.UnitFilterKeepsMatchingFiles;
var
  mRequest: TMcpReferenceRequest;
  mText: string;
begin
  Add('C:\P\Index.Memory.pas', 1, TIndexAccess.Write);
  Add('C:\P\Lsp.Hover.pas', 2, TIndexAccess.Write);
  mRequest := TMcpReferenceRequest.Named('X');
  mRequest.UnitFilter := 'index.';
  mText := TMcpReferenceReport.Report(FFound, FSymbol, mRequest, LineText, '');
  Assert.IsTrue(mText.StartsWith('1 Verwendungen'), mText);
  Assert.IsFalse(mText.Contains('Lsp.Hover'), mText);
  mRequest.UnitFilter := 'Nirgends';
  mText := TMcpReferenceReport.Report(FFound, FSymbol, mRequest, LineText, '');
  Assert.IsTrue(mText.Contains('Keine Verwendungen in Units mit "Nirgends".'), mText);
end;

procedure TMcpReferenceReportTests.LimitAppliesPerGroup;
var
  mIndex: Integer;
  mText: string;
begin
  for mIndex := 1 to TMcpReferenceReport.cMaxPerGroup + 5 do
  begin
    Add('C:\P\A.pas', mIndex, TIndexAccess.Read);
  end;
  Add('C:\P\B.pas', 1, TIndexAccess.Write);
  mText := TMcpReferenceReport.Report(FFound, FSymbol, TMcpReferenceRequest.Named('X'), LineText, '');
  // Die eine schreibende Stelle geht nicht unter, obwohl die lesenden über der Grenze liegen.
  Assert.IsTrue(mText.Contains('C:\P\B.pas:1: Zeile 1'), mText);
  Assert.IsTrue(mText.Contains('… 5 weitere'), mText);
end;

procedure TMcpReferenceReportTests.JsonCarriesAccessPerHit;
var
  mRequest: TMcpReferenceRequest;
  mValue: TJSONValue;
  mRoot: TJSONObject;
  mItems: TJSONArray;
  mItem: TJSONObject;
begin
  Add('C:\P\A.pas', 7, TIndexAccess.Read);
  Add('C:\P\B.pas', 9, TIndexAccess.Address);
  mRequest := TMcpReferenceRequest.Named('X');
  mRequest.AsJson := True;
  mValue := TJSONObject.ParseJSONValue(TMcpReferenceReport.Report(FFound, FSymbol, mRequest, LineText, 'Hinweis'));
  try
    Assert.IsTrue(mValue is TJSONObject);
    mRoot := TJSONObject(mValue);
    Assert.AreEqual(2, mRoot.GetValue<Integer>('total'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('counts.address'));
    Assert.AreEqual('Hinweis', mRoot.GetValue<string>('hint'));
    mItems := mRoot.GetValue<TJSONArray>('references');
    Assert.AreEqual(2, Integer(mItems.Count));
    // Adresse steht vor lesend.
    mItem := mItems.Items[0] as TJSONObject;
    Assert.AreEqual('address', mItem.GetValue<string>('access'));
    Assert.AreEqual(9, mItem.GetValue<Integer>('line'));
    Assert.AreEqual(3, mItem.GetValue<Integer>('column'));
    Assert.AreEqual('Zeile 9', mItem.GetValue<string>('text'));
    Assert.IsTrue(mItem.GetValue<Boolean>('certain'));
  finally
    mValue.Free;
  end;
end;

procedure TMcpReferenceReportTests.ParsesArguments;
var
  mArguments: TJSONObject;
  mRequest: TMcpReferenceRequest;
begin
  mArguments := TJSONObject.ParseJSONValue('{"name":"TFoo.Bar","access":"write, address","unit":"Index",' +
    '"format":"json"}') as TJSONObject;
  try
    mRequest := TMcpReferenceRequest.FromArguments(mArguments);
  finally
    mArguments.Free;
  end;
  Assert.AreEqual('TFoo.Bar', mRequest.Name);
  Assert.AreEqual('write,address', AccessNames(mRequest.Accesses));
  Assert.AreEqual('Index', mRequest.UnitFilter);
  Assert.IsTrue(mRequest.AsJson);
  Assert.IsTrue(TMcpReferenceRequest.Named('X').AllAccesses);
  mArguments := TJSONObject.ParseJSONValue('{"name":"X","access":"all"}') as TJSONObject;
  try
    Assert.IsTrue(TMcpReferenceRequest.FromArguments(mArguments).AllAccesses);
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"name":"X","access":"schreiben"}') as TJSONObject;
  try
    Assert.WillRaise(
      procedure
      begin
        TMcpReferenceRequest.FromArguments(mArguments);
      end, EMcpToolError);
  finally
    mArguments.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpReferenceReportTests);

end.
