/// <summary>Tests des Befehls atlas.server.mentionNames (#2139): Namen aus Issue-Texten gegen den Index auflösen.</summary>
unit Lsp.Adapters.MentionNames.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.MentionNames;

type
  /// <summary>Units, Typen, Methoden, Bibliotheken, Mehrdeutiges und unvollständiger Index.</summary>
  [TestFixture]
  TLspMentionNamesTests = class
  private
    /// <summary>Index mit drei Projekt-Units und einer Bibliothek.</summary>
    FIndex: ISymbolIndex;
    /// <summary>Arbeitsbereiche des Servers; Vorgabe ist einer, fertig, ohne eigene Dateien.</summary>
    FWorkspaces: TArray<TLspMentionWorkspace>;
    /// <summary>Unit AName mit den Symbolen ASymbols („Typ“ oder „Typ.Methode“) in FIndex aufnehmen.</summary>
    procedure AddUnit(const AName: string; ALibrary: Boolean; const ASymbols: TArray<string>);
    /// <summary>Wie AddUnit, für eine Projekt-Unit im Ordner AFolder.</summary>
    procedure AddUnitIn(const AFolder, AName: string; ALibrary: Boolean; const ASymbols: TArray<string>);
    /// <summary>Projekte Kasse und Lager in FWorkspaces, je mit eigener uMain; Kasse ist zuerst eingelesen.</summary>
    procedure AddTwoProjects;
    /// <summary>Antwort auf ANames als JSON-Text.</summary>
    function Ask(const ANames: string): string;
    /// <summary>Antwort auf ANames für das Projekt AProject als JSON-Text.</summary>
    function AskFor(const AProject, ANames: string): string;
    /// <summary>Gilt die Antwort für das Projekt AProject als vollständig?</summary>
    function CompleteFor(const AProject: string): Boolean;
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
    /// <summary>Gleichnamige Units: Es zählt die des gefragten Projekts, nicht die zuerst eingelesene.</summary>
    [Test]
    procedure NamesakeOfAskedProjectCounts;
    /// <summary>Eine Klasse in Units zweier Projekte ist für das gefragte Projekt eindeutig.</summary>
    [Test]
    procedure SymbolOfAskedProjectIsNotAmbiguous;
    /// <summary>Was nur in anderen Projekten steht, zählt weiter, außer es liegt in einer Unit mit dem Namen einer
    /// eigenen.</summary>
    [Test]
    procedure OtherProjectsFillGaps;
    /// <summary>Eine Unit im Projektordner gehört auch ohne Eintrag zum Projekt, außer sie gehört einem anderen.
    /// </summary>
    [Test]
    procedure UnlistedUnitInProjectFolderCounts;
    /// <summary>Vollständig erst, wenn das gefragte Projekt geladen und indiziert ist und kein anderes mehr lädt.
    /// </summary>
    [Test]
    procedure CompleteNeedsTheAskedProject;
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
  Atlas.Common.Index.SymbolIndex;

const
  /// <summary>Projekte von AddTwoProjects, wie sie in der Anfrage stehen.</summary>
  cKasse = 'C:/Kasse/Kasse.dproj';
  cLager = 'C:/Lager/Lager.dproj';

/// <summary>Eintrag der Antwort zum Symbol AName der Unit AUnitName mit der Art AKind.</summary>
function Symbol(const AName, AUnitName, AKind: string): string;
begin
  Result := Format('{"name":"%s","unit":"%s","file":"C:\\P\\%s.pas","kind":"%s"}', [AName, AUnitName, AUnitName,
    AKind]);
end;

/// <summary>Fertiger Arbeitsbereich des Projekts AProject mit den Dateien AFiles.</summary>
function Workspace(const AProject: string; const AFiles: TArray<string>): TLspMentionWorkspace;
begin
  Result.Project := AProject;
  Result.Files := AFiles;
  Result.Indexed := True;
  Result.Ready := True;
end;

{ TLspMentionNamesTests }

procedure TLspMentionNamesTests.AddUnit(const AName: string; ALibrary: Boolean; const ASymbols: TArray<string>);
begin
  AddUnitIn('C:\P', AName, ALibrary, ASymbols);
end;

procedure TLspMentionNamesTests.AddUnitIn(const AFolder, AName: string; ALibrary: Boolean;
  const ASymbols: TArray<string>);
var
  mUnit: TUnitIndex;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := AFolder + '\' + AName + '.pas';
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
  FWorkspaces := TArray<TLspMentionWorkspace>.Create(Workspace('C:\P\Shop.dproj', nil));
end;

procedure TLspMentionNamesTests.AddTwoProjects;
begin
  AddUnitIn('C:\Kasse', 'uMain', False, ['TMainForm', 'TBeleg']);
  AddUnitIn('C:\Lager', 'uMain', False, ['TFach']);
  AddUnitIn('C:\Lager', 'uLagerMain', False, ['TMainForm']);
  FWorkspaces := TArray<TLspMentionWorkspace>.Create(
    Workspace('C:\Kasse\Kasse.dproj', TArray<string>.Create('C:\Kasse\uMain.pas')),
    Workspace('C:\Lager\Lager.dproj', TArray<string>.Create('C:\Lager\uMain.pas', 'C:\Lager\uLagerMain.pas')));
end;

procedure TLspMentionNamesTests.TearDown;
begin
  FIndex := nil;
  FWorkspaces := nil;
end;

function TLspMentionNamesTests.Ask(const ANames: string): string;
begin
  Result := AskFor('', ANames);
end;

function TLspMentionNamesTests.CompleteFor(const AProject: string): Boolean;
begin
  Result := AskFor(AProject, '[]').StartsWith('{"complete":true');
end;

function TLspMentionNamesTests.AskFor(const AProject, ANames: string): string;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(Format('[{"project":"%s","names":%s}]', [AProject, ANames])) as TJSONArray;
  try
    mAnswer := TLspMentionNames.Run(mArguments, FIndex, FWorkspaces);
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
begin
  AddUnitIn('C:\Kopie', 'Shop.Lager', False, ['TLager']);
  Assert.AreEqual('{"complete":true,"units":[{"name":"Shop.Lager","file":"C:\\P\\Shop.Lager.pas"}],"symbols":[' +
    Symbol('TLager', 'Shop.Lager', 'type') + ']}', Ask('["Shop.Lager","TLager"]'));
end;

procedure TLspMentionNamesTests.NamesakeOfAskedProjectCounts;
begin
  AddTwoProjects;
  Assert.AreEqual('{"complete":true,"units":[{"name":"uMain","file":"C:\\Lager\\uMain.pas"}],"symbols":[]}',
    AskFor(cLager, '["umain"]'));
  Assert.AreEqual('{"complete":true,"units":[{"name":"uMain","file":"C:\\Kasse\\uMain.pas"}],"symbols":[]}',
    AskFor(cKasse, '["umain"]'));
end;

procedure TLspMentionNamesTests.SymbolOfAskedProjectIsNotAmbiguous;
const
  cAnswer = '{"complete":true,"units":[],"symbols":[{"name":"TMainForm","unit":"%s","file":"C:\\%s.pas",' +
    '"kind":"type"}]}';
begin
  AddTwoProjects;
  Assert.AreEqual(Format(cAnswer, ['uLagerMain', 'Lager\\uLagerMain']), AskFor(cLager, '["TMainForm"]'));
  Assert.AreEqual(Format(cAnswer, ['uMain', 'Kasse\\uMain']), AskFor(cKasse, '["TMainForm"]'));
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[]}', Ask('["TMainForm"]'), 'ohne Projekt mehrdeutig');
end;

procedure TLspMentionNamesTests.OtherProjectsFillGaps;
begin
  AddTwoProjects;
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[' + Symbol('TKasse', 'Shop.Kasse', 'type') + ']}',
    AskFor(cLager, '["TKasse"]'));
  Assert.AreEqual('{"complete":true,"units":[],"symbols":[]}', AskFor(cLager, '["TBeleg"]'),
    'steht in der uMain von Kasse, nicht in der eigenen');
end;

procedure TLspMentionNamesTests.UnlistedUnitInProjectFolderCounts;
const
  cAnswer = '{"complete":true,"units":[{"name":"uMain","file":"C:\\%s\\uMain.pas"}],"symbols":[]}';
begin
  AddTwoProjects;
  FWorkspaces[1].Files := nil;
  Assert.AreEqual(Format(cAnswer, ['Lager']), AskFor(cLager, '["uMain"]'));
  FWorkspaces[1].Project := 'C:\Haupt.dproj';
  Assert.AreEqual(Format(cAnswer, ['Lager']), AskFor('C:/Haupt.dproj', '["uMain"]'), 'die andere gehört zu Kasse');
end;

procedure TLspMentionNamesTests.CompleteNeedsTheAskedProject;
begin
  AddTwoProjects;
  Assert.IsTrue(CompleteFor(cLager));
  Assert.IsFalse(CompleteFor('C:/Neu/Neu.dproj'), 'noch nicht geladen');
  FWorkspaces[1].Indexed := False;
  Assert.IsFalse(CompleteFor(cLager), 'zurückgestellt');
  Assert.IsTrue(CompleteFor(cKasse), 'auf ein zurückgestelltes anderes wartet niemand');
  Assert.IsTrue(CompleteFor(''), 'ohne Projekt');
  FWorkspaces[1].Ready := False;
  Assert.IsFalse(CompleteFor(cKasse), 'das andere lädt noch');
  FWorkspaces := TArray<TLspMentionWorkspace>.Create(Workspace('', nil));
  Assert.IsFalse(CompleteFor(''), 'kein Projekt geladen');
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
  mAnswer := TLspMentionNames.Run(nil, nil, nil);
  try
    Assert.AreEqual('{"complete":false,"units":[],"symbols":[]}', mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMentionNamesTests);

end.
