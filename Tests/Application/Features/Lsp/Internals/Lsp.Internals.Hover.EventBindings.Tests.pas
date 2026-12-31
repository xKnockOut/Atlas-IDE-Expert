unit Lsp.Internals.Hover.EventBindings.Tests;

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.Hover;

type
  /// <summary>Verdrahtete Handler im Hover über Ereignis-Eigenschaften (#2592).</summary>
  [TestFixture]
  TLspHoverEventBindingsTests = class
  public
    [Test]
    procedure ComponentShowsFormBinding;
    [Test]
    procedure CodeAssignmentAndNilWithPlace;
    [Test]
    procedure WithoutObjectListsAllOfUnit;
    [Test]
    procedure NoBindingShowsHint;
    [Test]
    procedure OtherPropertiesHaveNoSection;
    [Test]
    procedure WritesEventBindingsForTooltip;
    [Test]
    procedure SelectCutsAfterMaximum;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Dfm.EventHandlers,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.Hover.EventBindings,
  Atlas.Tests.SourceText;

const
  cFile = 'C:\P\Kunde.pas';
  cFormFile = 'C:\P\Kunde.dfm';
  cUnit =
    'unit Kunde;'#10 +                                             // 0
    'interface'#10 +                                               // 1
    'type'#10 +                                                    // 2
    '  TNotifyEvent = procedure(Sender: TObject) of object;'#10 +  // 3
    '  TButton = class'#10 +                                       // 4
    '  private'#10 +                                               // 5
    '    FOnClick: TNotifyEvent;'#10 +                             // 6
    '    FCaption: string;'#10 +                                   // 7
    '  public'#10 +                                                // 8
    '    property OnClick: TNotifyEvent read FOnClick write FOnClick;'#10 + // 9
    '    property Caption: string read FCaption write FCaption;'#10 + // 10
    '  end;'#10 +                                                  // 11
    '  TfrmKunde = class'#10 +                                     // 12
    '    btnSpeichern: TButton;'#10 +                              // 13
    '    btnAbbrechen: TButton;'#10 +                              // 14
    '    btnHilfe: TButton;'#10 +                                  // 15
    '    procedure btnSpeichernClick(Sender: TObject);'#10 +       // 16
    '    procedure Klick(Sender: TObject);'#10 +                   // 17
    '    procedure Lauf;'#10 +                                     // 18
    '  end;'#10 +                                                  // 19
    'implementation'#10 +                                          // 20
    'procedure TfrmKunde.btnSpeichernClick(Sender: TObject);'#10 + // 21
    'begin'#10 +                                                   // 22
    'end;'#10 +                                                    // 23
    'procedure TfrmKunde.Klick(Sender: TObject);'#10 +             // 24
    'begin'#10 +                                                   // 25
    'end;'#10 +                                                    // 26
    'procedure TfrmKunde.Lauf;'#10 +                               // 27
    'begin'#10 +                                                   // 28
    '  btnAbbrechen.OnClick := Klick;'#10 +                        // 29
    '  btnAbbrechen.OnClick := nil;'#10 +                          // 30
    '  if Assigned(btnSpeichern.OnClick) then'#10 +                // 31
    '    btnHilfe.OnClick(Self);'#10 +                             // 32
    '  btnSpeichern.Caption := ''x'';'#10 +                        // 33
    'end;'#10 +                                                    // 34
    'end.';

  cForm =
    'object frmKunde: TfrmKunde'#13#10 +
    '  object btnSpeichern: TButton'#13#10 +
    '    OnClick = btnSpeichernClick'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

function InfoAt(const AMarker: string): THoverInfo;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TSyntaxTreeCache.Parse(cUnit);
    try
      Result := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex,
        function(const AFileName: string; out AText: string): Boolean
        begin
          Result := SameText(AFileName, cFormFile);
          AText := cForm;
        end), mTree, cUnit, cFile, TTestSource.PositionOf(cUnit, AMarker, 1));
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

{ TLspHoverEventBindingsTests }

procedure TLspHoverEventBindingsTests.ComponentShowsFormBinding;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('OnClick) then');
  Assert.AreEqual('OnClick', mInfo.EventBindings.Event);
  Assert.AreEqual(1, Integer(Length(mInfo.EventBindings.Items)));
  Assert.AreEqual('form', mInfo.EventBindings.Items[0].Origin);
  Assert.AreEqual('btnSpeichern', mInfo.EventBindings.Items[0].Component);
  Assert.AreEqual('btnSpeichernClick', mInfo.EventBindings.Items[0].Handler);
  Assert.AreEqual(cFormFile, mInfo.EventBindings.Items[0].SourceFile);
  Assert.AreEqual(2, mInfo.EventBindings.Items[0].SourceLine);
  // Sprung zum Rumpf des Handlers.
  Assert.AreEqual(cFile, mInfo.EventBindings.Items[0].HandlerFile);
  Assert.AreEqual(22, mInfo.EventBindings.Items[0].HandlerLine);
end;

procedure TLspHoverEventBindingsTests.CodeAssignmentAndNilWithPlace;
var
  mInfo: THoverInfo;
  mLanguage: TTextLanguage;
begin
  mInfo := InfoAt('OnClick := Klick');
  Assert.AreEqual(2, Integer(Length(mInfo.EventBindings.Items)));
  Assert.AreEqual('code', mInfo.EventBindings.Items[0].Origin);
  Assert.AreEqual('Klick', mInfo.EventBindings.Items[0].Handler);
  Assert.AreEqual(29, mInfo.EventBindings.Items[0].SourceLine);
  Assert.AreEqual(25, mInfo.EventBindings.Items[0].HandlerLine);
  Assert.IsTrue(mInfo.EventBindings.Items[1].Cleared);
  Assert.AreEqual('', mInfo.EventBindings.Items[1].Handler);
  Assert.AreEqual(30, mInfo.EventBindings.Items[1].SourceLine);
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  try
    Assert.Contains(mInfo.EventBindings.ToPlainText, 'Code  btnAbbrechen.OnClick → Klick  Kunde.pas:30');
    Assert.Contains(mInfo.EventBindings.ToPlainText, 'btnAbbrechen.OnClick := nil · wird gelöst in Kunde.pas:31');
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TLspHoverEventBindingsTests.WithoutObjectListsAllOfUnit;
var
  mInfo: THoverInfo;
begin
  // Über der Deklaration der Eigenschaft: alle Belegungen der Unit.
  mInfo := InfoAt('OnClick: TNotifyEvent read');
  Assert.AreEqual(3, Integer(Length(mInfo.EventBindings.Items)));
end;

procedure TLspHoverEventBindingsTests.NoBindingShowsHint;
var
  mInfo: THoverInfo;
  mLanguage: TTextLanguage;
begin
  mInfo := InfoAt('OnClick(Self)');
  Assert.IsFalse(mInfo.EventBindings.IsEmpty);
  Assert.AreEqual(0, Integer(Length(mInfo.EventBindings.Items)));
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  try
    Assert.AreEqual('Kein Handler gefunden (Formulare und Code der Unit)', mInfo.EventBindings.ToPlainText);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TLspHoverEventBindingsTests.OtherPropertiesHaveNoSection;
begin
  Assert.IsTrue(InfoAt('Caption := ').EventBindings.IsEmpty);
end;

procedure TLspHoverEventBindingsTests.WritesEventBindingsForTooltip;
var
  mJson, mEvents: TJSONObject;
  mItem: TJSONValue;
begin
  mJson := InfoAt('OnClick) then').ToAtlasJson;
  try
    mEvents := mJson.GetValue('eventBindings') as TJSONObject;
    Assert.AreEqual('OnClick', mEvents.GetValue<string>('event'));
    mItem := (mEvents.GetValue('items') as TJSONArray).Items[0];
    Assert.AreEqual('form', mItem.GetValue<string>('origin'));
    Assert.AreEqual('btnSpeichernClick', mItem.GetValue<string>('handler'));
    Assert.AreEqual(cFormFile, mItem.GetValue<string>('source'));
    Assert.AreEqual(cFile, mItem.GetValue<string>('file'));
    Assert.AreEqual(22, mItem.GetValue<Integer>('line'));
  finally
    mJson.Free;
  end;
  mJson := InfoAt('Caption := ').ToAtlasJson;
  try
    Assert.IsNull(mJson.GetValue('eventBindings'));
  finally
    mJson.Free;
  end;
end;

procedure TLspHoverEventBindingsTests.SelectCutsAfterMaximum;
var
  mHandlers: TArray<TEventHandler>;
  mIndex: Integer;
  mBindings: THoverEventBindings;
begin
  SetLength(mHandlers, THoverEventBindings.cMaxItems + 3);
  for mIndex := 0 to High(mHandlers) do
  begin
    mHandlers[mIndex] := Default(TEventHandler);
    mHandlers[mIndex].Event := 'OnClick';
    mHandlers[mIndex].Component := 'b' + IntToStr(mIndex);
    mHandlers[mIndex].Handler := 'Klick';
    mHandlers[mIndex].Line := -1;
  end;
  mBindings := THoverEventBindings.Select(mHandlers, 'onclick', '');
  Assert.AreEqual(THoverEventBindings.cMaxItems, Integer(Length(mBindings.Items)));
  Assert.AreEqual(3, mBindings.Omitted);
  Assert.AreEqual(1, Integer(Length(THoverEventBindings.Select(mHandlers, 'OnClick', 'B4').Items)));
  Assert.AreEqual(0, Integer(Length(THoverEventBindings.Select(mHandlers, 'OnChange', '').Items)));
end;

end.
