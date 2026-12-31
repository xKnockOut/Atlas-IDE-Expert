unit Atlas.IDE.Editor.Hover.Hosting.Layout.Facts.Tests;

// Tests der Zusatzabschnitte im Hover-Satz: Typargumente (#2566), Wirkungen (#3928), verdrahtete Handler (#2592) und
// „Kann auslösen“ (#2598), jeweils aus der Antwort des Servers (TAtlasHoverResponse.FromHover) gelesen und mit den
// Messwerten aus Atlas.IDE.Editor.Hover.Hosting.Layout.TestSupport gesetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverLayoutFactsTests = class
  public
    /// <summary>atlas.bindings, eventBindings und raises kommen samt Sprungzielen nach Data.Facts.</summary>
    [Test]
    procedure ReadsFactsFromServer;
    /// <summary>Ohne die Felder bleiben die Abschnitte leer.</summary>
    [Test]
    procedure NoFactsWithoutFields;
    /// <summary>Weg, Fundstelle und RTL-Zusatz einer Ausnahme; Grenzen als Zeile.</summary>
    [Test]
    procedure RaiseDetailAndLimits;
    /// <summary>Bindungszeile: „T = “ und der Typ als Verweis mit Klickfläche Jump, dahinter die Herkunft.</summary>
    [Test]
    procedure BindingsLineWithJump;
    /// <summary>Verdrahtet: Handler mit Rumpf als Verweis, nil-Zuweisung als „gelöst in“, weitere gezählt.</summary>
    [Test]
    procedure EventBindingsRows;
    /// <summary>Ereignis ohne Belegung: der Hinweis statt einer leeren Liste.</summary>
    [Test]
    procedure EventWithoutHandler;
    /// <summary>atlas.effects: Text des Servers und die führende Stelle als Sprungziel.</summary>
    [Test]
    procedure ReadsEffectsWithLeadSite;
    /// <summary>Ohne Fundort bleibt nur die Zeile; ein Index außerhalb der Liste zählt nicht.</summary>
    [Test]
    procedure EffectsWithoutPlace;
    /// <summary>Zeilen „Wirkungen“ und „Erste Stelle“ zwischen Deklaration und den übrigen Abschnitten.</summary>
    [Test]
    procedure EffectsRowsWithJump;
    /// <summary>Kann auslösen: Überschrift mit Tiefe, Klassen als Verweise, Weg und Grenzen.</summary>
    [Test]
    procedure RaisesSection;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Internals.Response,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.Layout.TestSupport;

const
  cBindings = '"bindings":{"declaration":"function Add(const Value: T): Integer","origin":"FList: TList<TFoo>",' +
    '"items":[{"name":"T","type":"TFoo","file":"C:\\P\\Foo.pas","line":4,"character":2}],"text":"T = TFoo"}';
  cEvents = '"eventBindings":{"event":"OnClick","items":[' +
    '{"origin":"form","component":"Button1","handler":"Button1Click","source":"C:\\P\\Main.dfm","sourceLine":88,' +
    '"file":"C:\\P\\Main.pas","line":40},' +
    '{"origin":"code","component":"FButton","handler":"","cleared":true,"source":"C:\\P\\Main.pas","sourceLine":56}],' +
    '"omitted":3,"text":"x"}';
  cRaises = '"raises":{"depth":3,"items":[' +
    '{"class":"EFOpenError","origin":"library","path":["TFileStream.Create","ReadText","Load"],"line":0},' +
    '{"class":"EConfig","origin":"raise","file":"C:\\P\\Parser.pas","line":411}],"virtualCalls":2,' +
    '"methodPointers":1}';

  cEffects = '"effects":{"summary":"blockiert (Warten: Sleep) · kein VCL","depth":4,"sites":[' +
    '{"kind":"thread","call":"TTask.Run","file":"C:\\P\\Main.pas","line":7},' +
    '{"kind":"wait","call":"Sleep","file":"C:\\P\\Cache.pas","line":143}],"lead":1}';

function DataOf(const AFields: string): TAtlasHoverData;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue('{"contents":"x","atlas":{"declaration":"procedure X"' + AFields + '}}');
  try
    Result := TAtlasHoverResponse.FromHover(mJson);
  finally
    mJson.Free;
  end;
end;

function LayoutOf(const AFields: string): TAtlasHoverLayout;
begin
  Result := BuildLayout(HoverTestInput(TAtlasHoverView.Create(DataOf(AFields)), 600));
end;

/// <summary>Indizes der Klickflächen Jump in ihrer Reihenfolge, durch Komma getrennt.</summary>
function JumpHits(const ALayout: TAtlasHoverLayout): string;
var
  mHit: TAtlasHoverHit;
begin
  Result := '';
  for mHit in ALayout.Hits do
  begin
    if mHit.Kind = TAtlasHoverHitKind.Jump then
    begin
      Result := Result + IntToStr(mHit.Index) + ',';
    end;
  end;
end;

{ THoverLayoutFactsTests }

procedure THoverLayoutFactsTests.ReadsFactsFromServer;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf(',' + cBindings + ',' + cEvents + ',' + cRaises);
  Assert.IsTrue(mData.Facts.HasBindings);
  Assert.AreEqual('FList: TList<TFoo>', mData.Facts.BindingsOrigin);
  Assert.AreEqual('TFoo', mData.Facts.Bindings[0].TypeName);
  Assert.AreEqual(0, mData.Facts.Bindings[0].Jump);
  Assert.AreEqual('OnClick', mData.Facts.Event);
  Assert.AreEqual(2, Integer(Length(mData.Facts.EventBindings)));
  Assert.IsTrue(mData.Facts.EventBindings[0].FromForm);
  Assert.AreEqual(1, mData.Facts.EventBindings[0].Jump, 'Rumpf des Handlers');
  Assert.IsTrue(mData.Facts.EventBindings[1].Cleared);
  Assert.AreEqual(-1, mData.Facts.EventBindings[1].Jump);
  Assert.AreEqual(3, mData.Facts.EventsOmitted);
  Assert.AreEqual(3, mData.Facts.RaisesDepth);
  Assert.AreEqual(-1, mData.Facts.Raises[0].Jump, 'RTL ohne Fundort');
  Assert.AreEqual(2, mData.Facts.Raises[1].Jump);
  Assert.AreEqual(3, Integer(Length(mData.Facts.Jumps)));
  Assert.AreEqual('C:\P\Main.pas', mData.Facts.Jumps[1].FileName);
  Assert.AreEqual(40, mData.Facts.Jumps[1].Line);
  Assert.AreEqual('EConfig', mData.Facts.Jumps[2].Name);
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutFactsTests.NoFactsWithoutFields;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf('');
  Assert.IsFalse(mData.Facts.HasBindings);
  Assert.IsFalse(mData.Facts.HasEvents);
  Assert.IsFalse(mData.Facts.HasRaises);
  Assert.AreEqual('', JumpHits(LayoutOf('')));
end;

procedure THoverLayoutFactsTests.RaiseDetailAndLimits;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf(',' + cRaises);
  Assert.AreEqual('TFileStream.Create ← ReadText ← Load (RTL)', mData.Facts.Raises[0].Detail('RTL'));
  Assert.AreEqual('Parser.pas:412', mData.Facts.Raises[1].Detail('RTL'));
  Assert.AreEqual('unvollständig: 2 virtuell, 1 Zeiger',
    mData.Facts.RaisesLimits('unvollständig', '%d virtuell', '%d Zeiger', 'Grenze'));
  mData.Facts.VirtualCalls := 0;
  mData.Facts.MethodPointers := 0;
  Assert.AreEqual('', mData.Facts.RaisesLimits('unvollständig', '%d virtuell', '%d Zeiger', 'Grenze'));
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutFactsTests.BindingsLineWithJump;
var
  mLayout: TAtlasHoverLayout;
  mType: Integer;
begin
  mLayout := LayoutOf(',' + cBindings);
  Assert.IsTrue(HoverItemOf(mLayout, 'T = ') >= 0);
  mType := HoverItemOf(mLayout, 'TFoo');
  Assert.IsTrue(mType >= 0);
  Assert.AreEqual('0,', JumpHits(mLayout));
  Assert.IsTrue(HoverItemOf(mLayout, 'TList<TFoo>') >= 0, 'Herkunft hinter der Bindung');
end;

procedure THoverLayoutFactsTests.EventBindingsRows;
var
  mLayout: TAtlasHoverLayout;
begin
  mLayout := LayoutOf(',' + cEvents);
  Assert.IsTrue(HoverItemOf(mLayout, 'Verdrahtet:') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Button1.OnClick') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Button1Click') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, '  Main.dfm:89') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Main.pas:57') >= 0, 'nil-Zuweisung mit Fundstelle');
  Assert.IsTrue(HoverItemOf(mLayout, '+ 3 weitere') >= 0);
  Assert.AreEqual('0,', JumpHits(mLayout), 'nur der Handler mit Rumpf');
end;

procedure THoverLayoutFactsTests.EventWithoutHandler;
var
  mLayout: TAtlasHoverLayout;
begin
  mLayout := LayoutOf(',"eventBindings":{"event":"OnChange","items":[],"text":"x"}');
  Assert.IsTrue(HoverItemOf(mLayout, 'Verdrahtet:') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Handler') >= 0, 'Hinweis „kein Handler“');
  Assert.AreEqual('', JumpHits(mLayout));
end;

procedure THoverLayoutFactsTests.ReadsEffectsWithLeadSite;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf(',' + cEffects);
  Assert.IsTrue(mData.Facts.HasEffects);
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', mData.Facts.Effects.Summary);
  Assert.AreEqual('Cache.pas:144', mData.Facts.Effects.Place);
  Assert.AreEqual(0, mData.Facts.Effects.Jump);
  Assert.AreEqual(1, Integer(Length(mData.Facts.Jumps)));
  Assert.AreEqual('Sleep', mData.Facts.Jumps[0].Name);
  Assert.AreEqual(143, mData.Facts.Jumps[0].Line);
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutFactsTests.EffectsWithoutPlace;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf(',"effects":{"summary":"startet Threads (TTask.Run)","sites":[{"kind":"thread"}],"lead":0}');
  Assert.IsTrue(mData.Facts.HasEffects);
  Assert.AreEqual('', mData.Facts.Effects.Place);
  Assert.AreEqual(-1, mData.Facts.Effects.Jump);
  mData := DataOf(',"effects":{"summary":"x","sites":[{"file":"C:\\P\\A.pas","line":1}],"lead":5}');
  Assert.AreEqual(-1, mData.Facts.Effects.Jump);
  mData := DataOf('');
  Assert.IsFalse(mData.Facts.HasEffects);
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutFactsTests.EffectsRowsWithJump;
var
  mLayout: TAtlasHoverLayout;
begin
  mLayout := LayoutOf(',' + cEffects);
  Assert.IsTrue(HoverItemOf(mLayout, 'Wirkungen: ') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'blockiert ') > HoverItemOf(mLayout, 'Wirkungen: '));
  Assert.IsTrue(HoverItemOf(mLayout, 'Erste Stelle: ') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Cache.pas:144') > HoverItemOf(mLayout, 'Erste Stelle: '));
  Assert.AreEqual('0,', JumpHits(mLayout), 'nur die Fundstelle ist ein Verweis');
end;

procedure THoverLayoutFactsTests.RaisesSection;
var
  mLayout: TAtlasHoverLayout;
begin
  mLayout := LayoutOf(',' + cRaises);
  Assert.IsTrue(HoverItemOf(mLayout, 'Kann auslösen (Tiefe 3)') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'EFOpenError') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'EConfig') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Parser.pas:412') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Zeiger') >= 0, 'Grenzen');
  Assert.AreEqual('0,', JumpHits(mLayout), 'nur EConfig hat eine Fundstelle');
end;

initialization
  TDUnitX.RegisterTestFixture(THoverLayoutFactsTests);

end.
