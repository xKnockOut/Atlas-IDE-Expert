/// <summary>Tests des Befehls atlas.server.mentionNames (#2139): Namen aus Issue-Texten gegen den Index auflösen.</summary>
unit Lsp.MentionNames.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  /// <summary>Units, Typen, Methoden, Bibliotheken, Mehrdeutiges und unvollständiger Index.</summary>
  [TestFixture]
  TLspMentionNamesTests = class
  private
    /// <summary>Index mit zwei Projekt-Units und einer Bibliothek.</summary>
    FIndex: ISymbolIndex;
    /// <summary>Unit AName mit den Symbolen ASymbols („Typ“ oder „Typ.Methode“) in FIndex aufnehmen.</summary>
    procedure AddUnit(const AName: string; ALibrary: Boolean; const ASymbols: TArray<string>);
    /// <summary>Antwort auf ANames als JSON-Text.</summary>
    function Ask(const ANames: string): string;
  public
    /// <summary>Legt den Index an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Index frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Units ohne Rücksicht auf Groß/Klein, in der Schreibweise des Quelltexts, je Name einmal.</summary>
    [Test]
    procedure UnitsInSourceSpelling;
    /// <summary>Typ und Methode mit ihrer Unit.</summary>
    [Test]
    procedure TypesAndMethodsNameTheirUnit;
    /// <summary>Einzelne Routinen und Methoden ohne Klasse zählen nicht.</summary>
    [Test]
    procedure BareRoutinesDoNotCount;
    /// <summary>Units und Klassen einer Bibliothek fehlen.</summary>
    [Test]
    procedure LibrariesAreSilent;
    /// <summary>Verschachtelte Typen und ihre Methoden mit vollem Namen und ihrer Art.</summary>
    [Test]
    procedure NestedTypesNameTheirKind;
    /// <summary>Steht eine Unit in zwei Projekten, nennen Unit und Klasse dieselbe Datei.</summary>
    [Test]
    procedure UnitAndSymbolNameTheSameFile;
    /// <summary>Ein Symbol in zwei Units fehlt.</summary>
    [Test]
    procedure AmbiguousSymbolIsLeftOut;
    /// <summary>Überladungen in einer Unit sind eindeutig.</summary>
    [Test]
    procedure OverloadsCountOnce;
    /// <summary>Ohne Argument und mit unfertigem Index: leere Listen, complete False.</summary>
    [Test]
    procedure IncompleteWithoutArguments;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Lsp.MentionNames;

/// <summary>Eintrag der Antwort zum Symbol AName der Unit AUnitName mit der Art AKind.</summary>
function Symbol(const AName, AUnitName, AKind: string): string;
begin
  Result := Format('{"name":"%s","unit":"%s","file":"C:\\P\\%s.pas","kind":"%s"}', [AName, AUnitName, AUnitName,
    AKind]);
end;

{ TLspMentionNamesTests }

procedure TLspMentionNamesTests.AddUnit(const AName: string; ALibrary: Boolean; const ASymbols: TArray<string>);
var
  mUnit: TUnitIndex;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := 'C:\P\' + AName + '.pas';
  mUnit.Library_ := ALibrary;
  SetLength(mUnit.Symbols, Length(ASymbols));
  for mIndex := 0 to High(ASymbols) do
  begin
    mParts := ASymbols[mIndex].Split(['.']);
    mUnit.Symbols[mIndex].Name := mParts[High(mParts)];
    mUnit.Symbols[mIndex].Kind := TIndexSymbolKind.ClassType;
    if Length(mParts) > 1 then
    begin
      mUnit.Symbols[mIndex].Container := string.Join('.', mParts, 0, High(mParts));
      if not mParts[High(mParts)].StartsWith('T') then
      begin
        mUnit.Symbols[mIndex].Kind := TIndexSymbolKind.Method;
      end;
    end
    else if not ASymbols[mIndex].StartsWith('T') then
    begin
      mUnit.Symbols[mIndex].Kind := TIndexSymbolKind.Routine;
    end;
  end;
  FIndex.AddUnit(mUnit);
end;

procedure TLspMentionNamesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  AddUnit('Shop.Kasse', False, ['TKasse', 'TKasse.Buchen', 'TKasse.Buchen', 'Runden', 'TDoppelt.Lauf']);
  AddUnit('Shop.Lager', False, ['TLager', 'TDoppelt.Lauf']);
  AddUnit('Shop.Bon', False, ['TBon', 'TBon.TZeile', 'TBon.TZeile.Drucken']);
  AddUnit('System.Classes', True, ['TStringList', 'TStringList.Add']);
end;

procedure TLspMentionNamesTests.TearDown;
begin
  FIndex := nil;
end;

function TLspMentionNamesTests.Ask(const ANames: string): string;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue('[{"names":' + ANames + '}]') as TJSONArray;
  try
    mAnswer := TLspMentionNames.Run(mArguments, [FIndex], True);
    try
      Result := mAnswer.ToJSON;
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspMentionNamesTests.UnitsInSourceSpelling;
begin
  Assert.AreEqual('{"complete":true,"units":[{"name":"Shop.Kasse","file":"C:\\P\\Shop.Kasse.pas"},' +
    '{"name":"Shop.Lager","file":"C:\\P\\Shop.Lager.pas"}],"symbols":[]}',
    Ask('["shop.kasse","Shop.Lager","SHOP.KASSE","Shop.Fehlt",""]'));
end;

procedure TLspMentionNamesTests.TypesAndMethodsNameTheirUnit;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[' + Symbol('TLager', 'Shop.Lager', 'type') + ',' +
    Symbol('TKasse.Buchen', 'Shop.Kasse', 'method') + ']}',
    Ask('["tlager","TKasse.buchen","TKasse.Fehlt","TLager.Buchen"]'));
end;

procedure TLspMentionNamesTests.NestedTypesNameTheirKind;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[' + Symbol('TBon.TZeile.Drucken', 'Shop.Bon', 'method') +
    ',' + Symbol('TBon.TZeile', 'Shop.Bon', 'type') + ']}',
    Ask('["TBon.TZeile.Drucken","TBon.TZeile","TZeile.Drucken","TZeile"]'));
end;

procedure TLspMentionNamesTests.UnitAndSymbolNameTheSameFile;
var
  mFirst, mSecond: ISymbolIndex;
  mUnit: TUnitIndex;
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mFirst := FIndex;
  mSecond := TSymbolIndex.Create;
  Assert.IsTrue(mFirst.FindUnit('Shop.Lager', mUnit));
  mUnit.FileName := 'C:\Kopie\Shop.Lager.pas';
  mSecond.AddUnit(mUnit);
  mArguments := TJSONObject.ParseJSONValue('[{"names":["Shop.Lager","TLager"]}]') as TJSONArray;
  try
    mAnswer := TLspMentionNames.Run(mArguments, [mFirst, mSecond], True);
    try
      Assert.AreEqual('{"complete":true,"units":[{"name":"Shop.Lager","file":"C:\\P\\Shop.Lager.pas"}],"symbols":[' +
        Symbol('TLager', 'Shop.Lager', 'type') + ']}', mAnswer.ToJSON);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspMentionNamesTests.BareRoutinesDoNotCount;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[]}', Ask('["Runden","Buchen"]'));
end;

procedure TLspMentionNamesTests.LibrariesAreSilent;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[]}',
    Ask('["System.Classes","TStringList","TStringList.Add"]'));
end;

procedure TLspMentionNamesTests.AmbiguousSymbolIsLeftOut;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[]}', Ask('["TDoppelt.Lauf"]'));
end;

procedure TLspMentionNamesTests.OverloadsCountOnce;
begin
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[' + Symbol('TKasse.Buchen', 'Shop.Kasse', 'method') + ']}',
    Ask('["TKasse.Buchen"]'));
end;

procedure TLspMentionNamesTests.IncompleteWithoutArguments;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TLspMentionNames.Run(nil, nil, False);
  try
    Assert.AreEqual('{"complete":false,"units":[],"symbols":[]}', mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMentionNamesTests);

end.
