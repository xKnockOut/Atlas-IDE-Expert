unit Lsp.Internals.CompletionUses.Tests;

// Vervollständigung im uses-Abschnitt (#469): Gruppen, ausgeblendete eingebundene Units, Kurzformen,
// Hinweis auf den anderen Abschnitt, Zirkelbezüge, Details und der Schalter completion.usesDetails; Units aus den
// Dateien der Bibliotheks-, Browsing- und Suchpfade (#4019).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Contract;

type
  [TestFixture]
  TCompletionUsesTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    // Unit-Dateien der Pfade (#4019); nil = keine Quelle.
    FUnitFiles: TArray<TUnitFileEntry>;
    /// <summary>TCompletionRequest.UnitUsable; nil = jede Unit.</summary>
    FUsable: TUnitUsableFunc;
    function ItemsAt(const AText, AMarker: string): TCompletionItems; overload;
    function ItemsAt(const AText, AMarker: string; AUsesDetails: Boolean): TCompletionItems; overload;
    procedure AddUnit(const AText, AFileName: string; ALibrary: Boolean);
    /// <summary>Hängt eine Unit-Datei an FUnitFiles.</summary>
    procedure AddFile(const AUnitName, AFileName: string; ALibrary: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GenerShowsGenericsUnitsGroupedAndSkipsUsedUnit;
    [Test]
    procedure FooterNamesUsedUnits;
    /// <summary>Der Index gibt seine Units als geteilten Stand heraus; die Liste darf ihn nicht umsortieren.
    /// </summary>
    [Test]
    procedure KeepsUnitOrderOfIndex;
    /// <summary>Der Namensindex merkt sich Stellen in diesem Stand: Die Liste im Rumpf nennt nach der im
    /// uses-Abschnitt dieselben Namen und Units wie davor.</summary>
    [Test]
    procedure BodyListStaysSameAfterUsesList;
    [Test]
    procedure ShortFormBecomesFullName;
    [Test]
    procedure UnitOfOtherSectionCarriesHint;
    [Test]
    procedure CircularReferenceInInterfaceOnly;
    [Test]
    procedure DetailsCarryPathAndTypes;
    [Test]
    procedure SwitchOffListsAllUnits;
    [Test]
    procedure WritesUsesDataToJson;
    [Test]
    procedure MatchesFromLaterNamePart;
    [Test]
    procedure GroupsAndShortPaths;
    [Test]
    procedure SiteReadsIncompleteListAndOtherSection;
    [Test]
    procedure FileUnitsJoinIndexUnitsWithoutDuplicates;
    [Test]
    procedure FileUnitsSkipUsedAndOwnUnits;
    /// <summary>#4338: Bibliotheks-Units, die der Compiler nicht findet, fehlen in der Liste, aus Dateien wie aus dem
    /// Index; nach Units, die nicht zum Getippten passen, und nach denen des Projekts wird nicht gefragt.</summary>
    [Test]
    procedure SkipsUnitsTheCompilerMisses;
    /// <summary>System und SysInit bindet der Compiler immer ein; als Einträge in uses taugen sie nicht.</summary>
    [Test]
    procedure ImplicitUnitsAreNotOffered;
    [Test]
    procedure CompiledOnlyFileUnitHasNoDetail;
    [Test]
    [Category('Benchmark')]
    procedure ManyFileUnitsStayFast;
    /// <summary>Großes Projekt mit vielen uses-Einträgen und Namespaces: Der Aufwand je Unit hängt nicht von deren
    /// Zahl ab, ohne Treffer wie mit vielen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyIndexUnitsWithNamespacesStayFast;
  end;

implementation

uses
  Lsp.Internals.Completion.Lists,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Lsp.Adapters.Completion,
  Lsp.Internals.CompletionJson,
  Lsp.Internals.CompletionUses,
  Lsp.Adapters.Completion.TestSupport,
  Atlas.Tests.SourceText,
  System.Diagnostics,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Settings,
  Lsp.Internals.Completion.Postfix;

const
  cHauptFile = 'C:\P\Haupt.pas';
  cBds = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\rtl\';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses System.SysUtils, Gener'#10 +
    'implementation'#10 +
    'uses System.Generics.Defaults;'#10 +
    'end.';

{ TCompletionUsesTests }

function TCompletionUsesTests.ItemsAt(const AText, AMarker: string): TCompletionItems;
begin
  Result := ItemsAt(AText, AMarker, True);
end;

function TCompletionUsesTests.ItemsAt(const AText, AMarker: string; AUsesDetails: Boolean): TCompletionItems;
var
  mTree: TSyntaxTree;
  mRequest: TCompletionRequest;
  mSettings: TCompletionSettings;
  mFiles: TArray<TUnitFileEntry>;
begin
  mTree := TPascalParser.Parse(AText);
  mRequest := TCompletionRequest.Create(AText, cHauptFile, TTestSource.PositionAfter(AText, AMarker));
  try
    if FUnitFiles <> nil then
    begin
      mFiles := FUnitFiles;
      mRequest.UnitFiles :=
        function: TArray<TUnitFileEntry>
        begin
          Result := mFiles;
        end;
    end;
    mRequest.Tree := mTree;
    mRequest.Resolver := FResolver;
    mRequest.Index := FIndex;
    mSettings := TCompletionSettings.Default;
    mSettings.UsesDetails := AUsesDetails;
    mRequest.Settings := mSettings;
    mRequest.UnitUsable := FUsable;
    Result := TCompletionLists.Collect(mRequest, TPostfixOptions.Default, nil);
  finally
    mRequest.Free;
    mTree.Free;
  end;
end;

procedure TCompletionUsesTests.AddUnit(const AText, AFileName: string; ALibrary: Boolean);
var
  mUnitInfo: TUnitIndex;
begin
  mUnitInfo := TIndexExtractor.ExtractText(AText, AFileName, nil);
  mUnitInfo.Library_ := ALibrary;
  FIndex.AddUnit(mUnitInfo);
end;

procedure TCompletionUsesTests.AddFile(const AUnitName, AFileName: string; ALibrary: Boolean);
var
  mEntry: TUnitFileEntry;
begin
  mEntry.UnitName := AUnitName;
  mEntry.FileName := AFileName;
  mEntry.Library_ := ALibrary;
  FUnitFiles := FUnitFiles + [mEntry];
end;

procedure TCompletionUsesTests.Setup;
begin
  FUnitFiles := nil;
  FIndex := TSymbolIndex.Create;
  AddUnit('unit uGeneratorBeleg;'#10'interface'#10'uses Haupt;'#10'implementation'#10'end.',
    'C:\P\uGeneratorBeleg.pas', False);
  AddUnit('unit uMitte;'#10'interface'#10'uses uZwei;'#10'implementation'#10'end.', 'C:\P\uMitte.pas', False);
  AddUnit('unit uZwei;'#10'interface'#10'uses Haupt;'#10'implementation'#10'end.', 'C:\P\uZwei.pas', False);
  AddUnit('unit System.SysUtils;'#10'interface'#10'type'#10'  Exception = class end;'#10'implementation'#10'end.',
    cBds + 'sys\System.SysUtils.pas', True);
  AddUnit('unit System.Classes;'#10'interface'#10'type'#10'  TStrings = class end;'#10'implementation'#10'end.',
    cBds + 'common\System.Classes.pas', True);
  AddUnit('unit System.Generics.Collections;'#10'interface'#10'type'#10 +
    '  TList<T> = class end;'#10'  TObjectList<T: class> = class end;'#10'  TDictionary<K, V> = class end;'#10 +
    '  TQueue<T> = class end;'#10'  TStack<T> = class end;'#10'  TPair<K, V> = record end;'#10 +
    '  TObjectStack<T> = class end;'#10'const'#10'  Groesse = 4;'#10'implementation'#10'end.',
    cBds + 'common\System.Generics.Collections.pas', True);
  AddUnit('unit System.Generics.Defaults;'#10'interface'#10'type'#10'  IComparer<T> = interface end;'#10 +
    'implementation'#10'end.', cBds + 'common\System.Generics.Defaults.pas', True);
  AddUnit('unit Spring.Collections.Generic;'#10'interface'#10'implementation'#10'end.',
    'C:\Libs\Spring\Source\Spring.Collections.Generic.pas', True);
  FResolver := TNameResolver.Create(FIndex);
  FResolver.Namespaces := ['System', 'Vcl'];
end;

procedure TCompletionUsesTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
  FUnitFiles := nil;
  FUsable := nil;
end;

procedure TCompletionUsesTests.SkipsUnitsTheCompilerMisses;
var
  mAsked: TStringList;
begin
  AddFile('Generator.Quelle', 'C:\BDS\source\Generator.Quelle.pas', True);
  mAsked := TStringList.Create;
  try
    FUsable :=
      function(const AUnitName: string): Boolean
      begin
        mAsked.Add(AUnitName);
        Result := AUnitName.StartsWith('System.');
      end;
    Assert.AreEqual('uGeneratorBeleg System.Generics.Defaults System.Generics.Collections',
      ItemNames(ItemsAt(cUnitHaupt, 'Gener')));
    Assert.IsTrue(mAsked.IndexOf('System.Classes') < 0, 'passt nicht zum Getippten');
    Assert.IsTrue(mAsked.IndexOf('uGeneratorBeleg') < 0, 'Unit des Projekts');
  finally
    FUsable := nil;
    mAsked.Free;
  end;
end;

procedure TCompletionUsesTests.GenerShowsGenericsUnitsGroupedAndSkipsUsedUnit;
var
  mItems: TCompletionItems;
begin
  // Abnahme: Projekt vor RTL vor Drittanbietern; System.SysUtils steht schon in der Liste.
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  Assert.AreEqual('uGeneratorBeleg System.Generics.Defaults System.Generics.Collections Spring.Collections.Generic',
    ItemNames(mItems));
  Assert.AreEqual('project', mItems.Items[0].UsesGroup);
  Assert.AreEqual('rtl', mItems.Items[1].UsesGroup);
  Assert.AreEqual('library', mItems.Items[3].UsesGroup);
  Assert.AreEqual(9, mItems.Items[1].Kind);
end;

procedure TCompletionUsesTests.FooterNamesUsedUnits;
var
  mItems: TCompletionItems;
begin
  // Nichts Eingebundenes passt zu "Gener": dann alle der Liste.
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  Assert.AreEqual(1, Integer(Length(mItems.Items[0].UsesHidden)));
  Assert.AreEqual('System.SysUtils', mItems.Items[0].UsesHidden[0]);
  // Passt eines, nur dieses.
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'Sys', []), ', Sys');
  Assert.AreEqual(1, Integer(Length(mItems.Items[0].UsesHidden)));
  Assert.AreEqual('System.SysUtils', mItems.Items[0].UsesHidden[0]);
  Assert.IsFalse((' ' + ItemNames(mItems) + ' ').Contains(' System.SysUtils '));
end;

procedure TCompletionUsesTests.KeepsUnitOrderOfIndex;
var
  mUnits: TArray<TUnitIndex>;
  mBefore, mAfter: string;
  mUnitInfo: TUnitIndex;
begin
  mUnits := FIndex.Units;
  mBefore := '';
  for mUnitInfo in mUnits do
  begin
    mBefore := mBefore + ' ' + mUnitInfo.UnitName;
  end;
  ItemsAt(cUnitHaupt, 'Gener');
  mAfter := '';
  for mUnitInfo in mUnits do
  begin
    mAfter := mAfter + ' ' + mUnitInfo.UnitName;
  end;
  Assert.AreEqual(mBefore, mAfter);
end;

procedure TCompletionUsesTests.BodyListStaysSameAfterUsesList;
const
  cBody = 'unit Haupt;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  Ruf'#10'end;'#10'end.';
var
  mBefore, mAfter: TCompletionItems;
  mIndex: Integer;
begin
  // Verschieden viele Namen je Unit: Vertauschte Units zeigen sich auch als Zugriff hinter dem Ende.
  AddUnit('unit uAlpha;'#10'interface'#10'procedure RufAlpha;'#10'implementation'#10'end.', 'C:\P\uAlpha.pas', False);
  AddUnit('unit uOmega;'#10'interface'#10'procedure RufOmega1;'#10'procedure RufOmega2;'#10'procedure RufOmega3;'#10 +
    'implementation'#10'end.', 'C:\P\uOmega.pas', False);
  AddUnit('unit uKappa;'#10'interface'#10'procedure RufKappa1;'#10'procedure RufKappa2;'#10'implementation'#10'end.',
    'C:\P\uKappa.pas', False);
  mBefore := ItemsAt(cBody, '  Ruf');
  ItemsAt(cUnitHaupt, 'Gener');
  mAfter := ItemsAt(cBody, '  Ruf');
  Assert.AreEqual(1, CountItems(mBefore, 'RufOmega3'));
  Assert.AreEqual(ItemNames(mBefore), ItemNames(mAfter));
  for mIndex := 0 to High(mBefore.Items) do
  begin
    Assert.AreEqual(mBefore.Items[mIndex].Detail, mAfter.Items[mIndex].Detail);
  end;
end;

procedure TCompletionUsesTests.ShortFormBecomesFullName;
var
  mText: string;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mText := StringReplace(cUnitHaupt, 'Gener', 'Classes', []);
  mItems := ItemsAt(mText, 'Classes');
  Assert.IsTrue(FindItem(mItems, 'System.Classes', mItem));
  Assert.IsTrue(mItem.HasTextEdit);
  Assert.AreEqual('System.Classes', mItem.TextEdit.NewText);
  Assert.AreEqual(2, mItem.TextEdit.Range.StartPos.Line);
  Assert.AreEqual(Integer(Length('uses System.SysUtils, ')), mItem.TextEdit.Range.StartPos.Character);
  Assert.AreEqual(Integer(Length('uses System.SysUtils, Classes')), mItem.TextEdit.Range.EndPos.Character);
  Assert.AreEqual('Classes', mItem.UsesFilter);
  // Mit Namespace getippt: ersetzt wird ab "System.".
  mText := StringReplace(cUnitHaupt, 'Gener', 'System.Cla', []);
  mItems := ItemsAt(mText, 'System.Cla');
  Assert.IsTrue(FindItem(mItems, 'System.Classes', mItem));
  Assert.AreEqual(Integer(Length('uses System.SysUtils, ')), mItem.TextEdit.Range.StartPos.Character);
  Assert.AreEqual('Classes', mItem.UsesFilter);
end;

procedure TCompletionUsesTests.UnitOfOtherSectionCarriesHint;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  Assert.IsTrue(FindItem(mItems, 'System.Generics.Defaults', mItem));
  Assert.AreEqual('implementation', mItem.UsesElsewhere);
  Assert.IsTrue(FindItem(mItems, 'System.Generics.Collections', mItem));
  Assert.AreEqual('', mItem.UsesElsewhere);
end;

procedure TCompletionUsesTests.CircularReferenceInInterfaceOnly;
var
  mText: string;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mText := StringReplace(cUnitHaupt, 'Gener', 'u', []);
  mItems := ItemsAt(mText, ', u');
  Assert.IsTrue(FindItem(mItems, 'uGeneratorBeleg', mItem));
  Assert.AreEqual('uGeneratorBeleg → Haupt', mItem.UsesCycle);
  Assert.IsTrue(FindItem(mItems, 'uMitte', mItem));
  Assert.AreEqual('uMitte → uZwei → Haupt', mItem.UsesCycle);
  // Im implementation-Teil ist ein Zirkelbezug erlaubt.
  mText := StringReplace(cUnitHaupt, 'uses System.Generics.Defaults;', 'uses System.Generics.Defaults, uG', []);
  mItems := ItemsAt(mText, ', uG');
  Assert.IsTrue(FindItem(mItems, 'uGeneratorBeleg', mItem));
  Assert.AreEqual('', mItem.UsesCycle);
  Assert.AreEqual('', mItem.UsesElsewhere);
end;

procedure TCompletionUsesTests.DetailsCarryPathAndTypes;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  Assert.IsTrue(FindItem(mItems, 'System.Generics.Collections', mItem));
  Assert.AreEqual('$(BDS)\source\rtl\common\System.Generics.Collections.pas', mItem.Detail);
  Assert.AreEqual('TList<T> TObjectList<T> TDictionary<K,V> TQueue<T> TStack<T> TPair<K,V>',
    string.Join(' ', mItem.UsesTypes));
  Assert.AreEqual(7, mItem.UsesTypeCount);
  Assert.IsTrue(FindItem(mItems, 'Spring.Collections.Generic', mItem));
  Assert.AreEqual('C:\Libs\Spring\Source\Spring.Collections.Generic.pas', mItem.Detail);
end;

procedure TCompletionUsesTests.SwitchOffListsAllUnits;
var
  mItems: TCompletionItems;
begin
  // Aus: schlichte Liste wie vor #469, auch mit der schon eingebundenen Unit und ohne Gruppen.
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'System.Sys', []), 'System.Sys', False);
  Assert.AreEqual('System.SysUtils', ItemNames(mItems));
  Assert.AreEqual('', mItems.Items[0].UsesGroup);
end;

procedure TCompletionUsesTests.WritesUsesDataToJson;
var
  mItems: TCompletionItems;
  mJson: TJSONArray;
  mData: TJSONObject;
begin
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  mJson := CompletionItemsToJson(Copy(mItems.Items, 1, 1), 0);
  try
    mData := (mJson.Items[0] as TJSONObject).GetValue('data') as TJSONObject;
    Assert.AreEqual('rtl', mData.GetValue<string>('usesGroup'));
    Assert.AreEqual('Generics.Defaults', mData.GetValue<string>('usesFilter'));
    Assert.AreEqual('implementation', mData.GetValue<string>('usesElsewhere'));
    Assert.AreEqual('["IComparer<T>"]', mData.GetValue('usesTypes').ToJSON);
    Assert.AreEqual('["System.SysUtils"]', mData.GetValue('usesHidden').ToJSON);
    Assert.IsNotNull((mJson.Items[0] as TJSONObject).GetValue('textEdit'));
  finally
    mJson.Free;
  end;
end;

procedure TCompletionUsesTests.MatchesFromLaterNamePart;
var
  mFound, mFull: TUsesMatch;
begin
  Assert.IsTrue(TCompletionUses.Match('System.Generics.Collections', 'Gener', ['System'],
    TCompletionMatching.Prefix, mFound));
  Assert.AreEqual('Generics.Collections', mFound.Filter);
  Assert.IsTrue(TCompletionUses.Match('System.Generics.Collections', 'System.Gen', ['System'],
    TCompletionMatching.Prefix, mFull));
  Assert.AreEqual('Generics.Collections', mFull.Filter);
  // Voller Name vor Namespace-Kurzform vor sonstigem Namensteil.
  Assert.IsTrue(mFull.Score > mFound.Score);
  Assert.IsTrue(TCompletionUses.Match('Spring.Collections.Generic', 'Gener', ['System'],
    TCompletionMatching.Prefix, mFull));
  Assert.IsTrue(mFound.Score > mFull.Score);
  Assert.IsFalse(TCompletionUses.Match('System.Classes', 'Gener', ['System'], TCompletionMatching.Prefix, mFound));
end;

procedure TCompletionUsesTests.GroupsAndShortPaths;
var
  mUnitInfo: TUnitIndex;
begin
  mUnitInfo := Default(TUnitIndex);
  mUnitInfo.UnitName := 'Vcl.Forms';
  mUnitInfo.FileName := 'D:\Quellen\Vcl.Forms.pas';
  Assert.AreEqual<TUsesGroup>(TUsesGroup.Project, TCompletionUses.GroupOf(mUnitInfo));
  mUnitInfo.Library_ := True;
  Assert.AreEqual<TUsesGroup>(TUsesGroup.Rtl, TCompletionUses.GroupOf(mUnitInfo));
  mUnitInfo.UnitName := 'IdHTTP';
  mUnitInfo.FileName := 'C:\Program Files\Embarcadero\Studio\23.0\source\Indy10\Protocols\IdHTTP.pas';
  Assert.AreEqual<TUsesGroup>(TUsesGroup.Rtl, TCompletionUses.GroupOf(mUnitInfo));
  mUnitInfo.FileName := 'C:\Komponenten\Indy\IdHTTP.pas';
  Assert.AreEqual<TUsesGroup>(TUsesGroup.Library_, TCompletionUses.GroupOf(mUnitInfo));
  Assert.AreEqual('$(BDS)\source\Indy10\Protocols\IdHTTP.pas',
    TCompletionUses.ShortPath('C:\Program Files\Embarcadero\Studio\23.0\source\Indy10\Protocols\IdHTTP.pas'));
  Assert.AreEqual('C:\Komponenten\Indy\IdHTTP.pas', TCompletionUses.ShortPath('C:\Komponenten\Indy\IdHTTP.pas'));
end;

procedure TCompletionUsesTests.SiteReadsIncompleteListAndOtherSection;
var
  mTree: TSyntaxTree;
  mSite: TUsesSite;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    mSite := TCompletionUses.SiteAt(mTree.Tokens, TTestSource.PositionAfter(cUnitHaupt, 'Gener'));
    Assert.AreEqual<TUsesSection>(TUsesSection.Interface_, mSite.Section);
    Assert.AreEqual('System.SysUtils', string.Join(',', mSite.Here));
    Assert.AreEqual('System.Generics.Defaults', string.Join(',', mSite.Other));
    mSite := TCompletionUses.SiteAt(mTree.Tokens, TTestSource.PositionAfter(cUnitHaupt, 'uses System.Gen'));
    Assert.AreEqual<TUsesSection>(TUsesSection.Implementation_, mSite.Section);
    Assert.AreEqual('', string.Join(',', mSite.Here));
    Assert.AreEqual('System.SysUtils,Gener', string.Join(',', mSite.Other));
  finally
    mTree.Free;
  end;
end;

procedure TCompletionUsesTests.FileUnitsJoinIndexUnitsWithoutDuplicates;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  // Abnahme #4019: Units nur aus den Pfaden erscheinen in ihrer Gruppe, die des Index einmal und mit Typen.
  AddFile('System.Net.HttpClient', cBds + 'net\System.Net.HttpClient.pas', True);
  AddFile('System.Generics.Collections', cBds + 'common\System.Generics.Collections.pas', True);
  AddFile('uGenerierteDaten', 'C:\P\Src\uGenerierteDaten.pas', False);
  AddFile('Spring.Generics.Extra', 'C:\Libs\Spring\Source\Spring.Generics.Extra.pas', True);
  mItems := ItemsAt(cUnitHaupt, 'Gener');
  Assert.AreEqual(6, Integer(Length(mItems.Items)), ItemNames(mItems));
  Assert.AreEqual('project', mItems.Items[1].UsesGroup, 'Projekt vor RTL');
  Assert.AreEqual('library', mItems.Items[4].UsesGroup, 'RTL vor Drittanbietern');
  Assert.IsTrue(FindItem(mItems, 'uGenerierteDaten', mItem));
  Assert.AreEqual('project', mItem.UsesGroup);
  Assert.AreEqual('C:\P\Src\uGenerierteDaten.pas', mItem.Detail);
  Assert.AreEqual(0, Integer(Length(mItem.UsesTypes)), 'ohne Index keine Typen');
  Assert.IsTrue(FindItem(mItems, 'Spring.Generics.Extra', mItem));
  Assert.AreEqual('library', mItem.UsesGroup);
  Assert.IsTrue(FindItem(mItems, 'System.Generics.Collections', mItem));
  Assert.AreEqual(7, mItem.UsesTypeCount, 'Eintrag aus dem Index');
  // Das Projekt bindet noch keine System.Net-Unit ein: Sie kommt allein aus den Pfaden.
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'System.Net.Ht', []), 'System.Net.Ht');
  Assert.IsTrue(FindItem(mItems, 'System.Net.HttpClient', mItem));
  Assert.AreEqual('rtl', mItem.UsesGroup);
  Assert.AreEqual('$(BDS)\source\rtl\net\System.Net.HttpClient.pas', mItem.Detail);
  Assert.AreEqual('System.Net.HttpClient', mItem.TextEdit.NewText);
end;

procedure TCompletionUsesTests.FileUnitsSkipUsedAndOwnUnits;
var
  mItems: TCompletionItems;
begin
  AddFile('System.SysUtils', cBds + 'sys\System.SysUtils.pas', True);
  AddFile('System.StrUtils', cBds + 'common\System.StrUtils.pas', True);
  AddFile('Haupt', cHauptFile, False);
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'System.S', []), ', System.S');
  Assert.IsTrue((' ' + ItemNames(mItems) + ' ').Contains(' System.StrUtils '));
  Assert.IsFalse((' ' + ItemNames(mItems) + ' ').Contains(' System.SysUtils '), 'schon eingebunden');
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'Hau', []), ', Hau');
  Assert.AreEqual('', ItemNames(mItems), 'die eigene Unit');
end;

procedure TCompletionUsesTests.ImplicitUnitsAreNotOffered;
var
  mItems: TCompletionItems;
begin
  AddFile('System', cBds + 'sys\System.pas', True);
  AddFile('SysInit', cBds + 'sys\SysInit.pas', True);
  AddUnit('unit System;'#10'interface'#10'implementation'#10'end.', cBds + 'sys\System.pas', True);
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'Sys', []), ', Sys');
  Assert.AreEqual(0, CountItems(mItems, 'System'));
  Assert.AreEqual(0, CountItems(mItems, 'SysInit'));
  Assert.AreEqual(1, CountItems(mItems, 'System.Classes'));
end;

procedure TCompletionUsesTests.CompiledOnlyFileUnitHasNoDetail;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  // Nur übersetzt: anbieten ja, aber ohne Detail (der Inhalt der .dcu bleibt unbekannt).
  AddFile('Vcl.Imaging.pngimage', 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win32\release\' +
    'Vcl.Imaging.pngimage.dcu', True);
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'pngim', []), 'pngim');
  Assert.IsTrue(FindItem(mItems, 'Vcl.Imaging.pngimage', mItem));
  Assert.AreEqual('rtl', mItem.UsesGroup);
  Assert.AreEqual('', mItem.Detail);
end;

procedure TCompletionUsesTests.ManyFileUnitsStayFast;
const
  cFiles = 20000;
var
  mIndex: Integer;
  mWatch: TStopwatch;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
  mElapsed: Int64;
begin
  // Große Browsing-Pfade (FMX, Data, Komponenten): gefiltert wird vor dem Anlegen der Einträge, die Antwort bleibt
  // schnell.
  for mIndex := 1 to cFiles do
  begin
    AddFile(Format('Bibliothek%d.Teil%d.Unit%d', [mIndex mod 50, mIndex mod 7, mIndex]),
      Format('C:\Libs\Teil%d\Unit%d.pas', [mIndex mod 7, mIndex]), True);
  end;
  AddFile('System.Net.HttpClient', cBds + 'net\System.Net.HttpClient.pas', True);
  mWatch := TStopwatch.StartNew;
  mItems := ItemsAt(StringReplace(cUnitHaupt, 'Gener', 'HttpCli', []), 'HttpCli');
  mElapsed := mWatch.ElapsedMilliseconds;
  Assert.IsTrue(FindItem(mItems, 'System.Net.HttpClient', mItem));
  Assert.IsTrue(mElapsed < 250, Format('%d ms für %d Unit-Dateien', [mElapsed, cFiles]));
end;

/// <summary>ACount uses-Einträge ohne Namespace, durch Komma getrennt.</summary>
function ManyUses(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := 'Classes';
  for mIndex := 2 to ACount do
  begin
    Result := Result + Format(', Teil%d', [mIndex]);
  end;
end;

procedure TCompletionUsesTests.ManyIndexUnitsWithNamespacesStayFast;
const
  cUnits = 5000;
  cLimitMs = 1000;
var
  mIndex: Integer;
  mText, mPrefix: string;
  mWatch: TStopwatch;
  mItems: TCompletionItems;
begin
  for mIndex := 1 to cUnits do
  begin
    AddUnit(Format('unit uGross%d;'#10'interface'#10'uses SysUtils, %s;'#10'implementation'#10'end.', [mIndex,
      ManyUses(10)]), Format('C:\P\uGross%d.pas', [mIndex]), False);
  end;
  FResolver.Namespaces := TestNamespaces;
  // Der Index legt seinen Stand beim ersten Lesen an.
  Assert.IsTrue(Length(FIndex.Units) > cUnits);
  for mPrefix in TArray<string>.Create('Zzz', 'uGro') do
  begin
    mText := Format('unit Haupt;'#10'interface'#10'uses %s, %s'#10'implementation'#10'uses %s;'#10'end.',
      [ManyUses(44), mPrefix, ManyUses(44)]);
    mWatch := TStopwatch.StartNew;
    mItems := ItemsAt(mText, ', ' + mPrefix);
    mWatch.Stop;
    Assert.AreEqual<Boolean>(mPrefix = 'uGro', Length(mItems.Items) > 0);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('"%s": %d ms für %d Units', [mPrefix,
      mWatch.ElapsedMilliseconds, cUnits]));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCompletionUsesTests);

end.
