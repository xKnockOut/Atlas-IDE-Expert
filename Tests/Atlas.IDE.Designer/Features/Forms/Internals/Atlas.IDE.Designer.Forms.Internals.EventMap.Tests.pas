unit Atlas.IDE.Designer.Forms.Internals.EventMap.Tests;

// Tests für die Ereignis-Karte (#612) auf Fixture-DFM und -Unit: Zuweisungen
// mit Zeilen, gemeinsamer Handler, leerer Handler, Handler ohne Zuweisung,
// Zuweisung ohne Methode, Gruppierung, Filter und Entfernen eines Handlers.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Internals.EventMap,
  Atlas.IDE.Designer.Forms.Contract.EventMap;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasEventMapTests = class
  private
    FRows: TArray<TAtlasEventRow>;
    function Row(const AComponent, AEvent: string): TAtlasEventRow;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Assignments;
    [Test]
    procedure Findings;
    [Test]
    procedure GroupByHandler;
    [Test]
    procedure FilterRows;
    [Test]
    procedure RemoveEmptyHandler;
    [Test]
    procedure SkeletonIgnoresComments;
    [Test]
    [Category('Benchmark')]
    procedure ManyHandlersStayLinear;
    [Test]
    procedure LayoutGroupsInFirstOrder;
    [Test]
    [Category('Benchmark')]
    procedure LargeFormRowsStayLinear;
    [Test]
    procedure HandlerRangeWithBlankLine;
    [Test]
    procedure MapsEventsForHosting;
    [Test]
    procedure WrappedHeadCountsAsHead;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Internals.FormModel,
  Atlas.IDE.Designer.Forms.Internals.FormUnit;

/// <summary>Prüfling als IAtlasEventMap.</summary>
function EventMapLogic: IAtlasEventMap;
begin
  Result := TAtlasEventMap.Create;
end;

/// <summary>Prüfling als IAtlasFormModel.</summary>
function FormModelLogic: IAtlasFormModel;
begin
  Result := TAtlasFormModel.Create;
end;

const
  cDfm =
    'object frmKunden: TfrmKunden' + #13#10 +
    '  Caption = ''Kunden''' + #13#10 +
    '  OnDestroy = FormDestroy' + #13#10 +
    '  object btnOk: TButton' + #13#10 +
    '    Action = actOk' + #13#10 +
    '    OnClick = btnOkClick' + #13#10 +
    '  end' + #13#10 +
    '  object edtName: TEdit' + #13#10 +
    '    OnChange = edtNameChange' + #13#10 +
    '    OnExit = edtNameExit' + #13#10 +
    '  end' + #13#10 +
    '  object alHaupt: TActionList' + #13#10 +
    '    object actOk: TAction' + #13#10 +
    '      Caption = ''OK''' + #13#10 +
    '      OnExecute = btnOkClick' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;

  cUnit =
    'unit uKunden;' + #13#10 +
    '' + #13#10 +
    'interface' + #13#10 +
    '' + #13#10 +
    'type' + #13#10 +
    '  TfrmKunden = class(TForm)' + #13#10 +
    '    btnOk: TButton;' + #13#10 +
    '    edtName: TEdit;' + #13#10 +
    '    procedure FormDestroy(Sender: TObject);' + #13#10 +
    '    procedure btnOkClick(Sender: TObject);' + #13#10 +
    '    procedure edtNameChange(Sender: TObject);' + #13#10 +
    '    procedure edtPlzExit(Sender: TObject);' + #13#10 +
    '  private' + #13#10 +
    '    procedure Pruefen(Sender: TObject);' + #13#10 +
    '  end;' + #13#10 +
    '' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    '{$R *.dfm}' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.FormDestroy(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  // später' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.btnOkClick(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  Pruefen(Sender);' + #13#10 +
    '  Close;' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.edtNameChange(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  btnOk.Enabled := edtName.Text <> '''';' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.edtPlzExit(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  Pruefen(Sender);' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.Pruefen(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'end.' + #13#10;

{ TAtlasEventMapTests }

function TAtlasEventMapTests.Row(const AComponent, AEvent: string): TAtlasEventRow;
var
  mRow: TAtlasEventRow;
begin
  for mRow in FRows do
  begin
    if SameText(mRow.Component, AComponent) and SameText(mRow.Event, AEvent) then
    begin
      Exit(mRow);
    end;
  end;
  Assert.Fail(AComponent + '.' + AEvent + ' fehlt');
  Result := Default(TAtlasEventRow);
end;

procedure TAtlasEventMapTests.Setup;
begin
  FRows := EventMapLogic.Rows(FormModelLogic.Parse(cDfm), EventMapLogic.Handlers(cUnit, 'TfrmKunden'));
end;

procedure TAtlasEventMapTests.TearDown;
begin
  // Array-Feld leeren, sonst zählt der Leckmonitor es dem Test zu.
  FRows := nil;
end;

procedure TAtlasEventMapTests.Assignments;
begin
  // Fünf Zuweisungen und ein Handler ohne Zuweisung; Pruefen ist privat und fehlt.
  Assert.AreEqual(6, Integer(Length(FRows)));
  Assert.AreEqual('TButton', Row('btnOk', 'OnClick').ClassName);
  Assert.AreEqual('btnOkClick', Row('btnOk', 'OnClick').Handler);
  Assert.AreEqual(25, Row('btnOk', 'OnClick').Line);
  Assert.AreEqual(5, Row('btnOk', 'OnClick').Lines);
  Assert.AreEqual(4, Row('frmKunden', 'OnDestroy').Lines);
  Assert.AreEqual(2, Row('actOk', 'OnExecute').UseCount);
  Assert.AreEqual(1, Row('edtName', 'OnChange').UseCount);
end;

procedure TAtlasEventMapTests.Findings;
begin
  Assert.AreEqual(Ord(TAtlasEventFinding.Empty), Ord(Row('frmKunden', 'OnDestroy').Finding));
  Assert.AreEqual(Ord(TAtlasEventFinding.None), Ord(Row('btnOk', 'OnClick').Finding));
  Assert.AreEqual(Ord(TAtlasEventFinding.Missing), Ord(Row('edtName', 'OnExit').Finding));
  Assert.AreEqual(-1, Row('edtName', 'OnExit').Line);
  Assert.AreEqual('edtPlzExit', Row('', '').Handler);
  Assert.AreEqual(Ord(TAtlasEventFinding.Unassigned), Ord(Row('', '').Finding));
  Assert.AreEqual(0, Row('', '').UseCount);
end;

procedure TAtlasEventMapTests.GroupByHandler;
var
  mSorted: TArray<TAtlasEventRow>;
  mIndex: Integer;
begin
  mSorted := EventMapLogic.Sorted(FRows, TAtlasEventGroup.Handler);
  // btnOkClick vorn, beide Zuweisungen nebeneinander, in der Reihenfolge des Formulars.
  Assert.AreEqual('btnOk', mSorted[0].Component);
  Assert.AreEqual('actOk', mSorted[1].Component);
  for mIndex := 1 to High(mSorted) do
  begin
    Assert.IsTrue(CompareText(mSorted[mIndex - 1].Handler, mSorted[mIndex].Handler) <= 0);
  end;
  mSorted := EventMapLogic.Sorted(FRows, TAtlasEventGroup.Event);
  Assert.AreEqual('', mSorted[0].Event);
  Assert.AreEqual('OnChange', mSorted[1].Event);
  Assert.AreEqual('frmKunden', EventMapLogic.GroupKey(Row('frmKunden', 'OnDestroy'), TAtlasEventGroup.Component));
end;

procedure TAtlasEventMapTests.FilterRows;
var
  mEvents: TArray<string>;
begin
  Assert.AreEqual(1, Integer(Length(EventMapLogic.Filter(FRows, '', 'OnClick', False))));
  Assert.AreEqual(2, Integer(Length(EventMapLogic.Filter(FRows, 'edtName', '', False))));
  Assert.AreEqual(3, Integer(Length(EventMapLogic.Filter(FRows, '', '', True))));
  Assert.AreEqual(1, Integer(Length(EventMapLogic.Filter(FRows, 'edt', 'OnExit', True))));
  mEvents := EventMapLogic.Events(FRows);
  Assert.AreEqual(5, Integer(Length(mEvents)));
  Assert.AreEqual('OnChange', mEvents[0]);
  Assert.AreEqual('OnExit', mEvents[4]);
end;

/// <summary>AUnit ohne Deklaration und Rumpf von AHandler, wie das Hosting sie nach HandlerRange löscht.</summary>
function RemoveHandler(AMap: TAtlasEventMap; const AUnit, AFormClass, AHandler: string): string;
var
  mUnit: TAtlasFormUnit;
  mLines: TAtlasHandlerLines;
begin
  Result := AUnit;
  if not AMap.HandlerRange(AUnit, AFormClass, AHandler, mLines) then
  begin
    Exit;
  end;
  mUnit := TAtlasFormUnit.Create(AUnit);
  // Erst hinten (Rumpf), dann vorn (Deklaration).
  Delete(mUnit.Lines, mLines.First, mLines.Last - mLines.First + 1);
  Delete(mUnit.Lines, mLines.Decl, mLines.DeclLast - mLines.Decl + 1);
  Result := mUnit.Text;
end;

procedure TAtlasEventMapTests.RemoveEmptyHandler;
var
  mText: string;
  mMap: TAtlasEventMap;
begin
  mMap := TAtlasEventMap.Create;
  try
    mText := RemoveHandler(mMap, cUnit, 'TfrmKunden', 'FormDestroy');
    Assert.IsFalse(mText.Contains('FormDestroy'));
    Assert.IsTrue(mText.Contains('    edtName: TEdit;' + #13#10 + '    procedure btnOkClick(Sender: TObject);'));
    Assert.IsTrue(mText.Contains('{$R *.dfm}' + #13#10 + #13#10 + 'procedure TfrmKunden.btnOkClick'));
    Assert.AreEqual(cUnit, RemoveHandler(mMap, cUnit, 'TfrmKunden', 'GibtEsNicht'));
  finally
    mMap.Free;
  end;
end;

procedure TAtlasEventMapTests.SkeletonIgnoresComments;
begin
  Assert.AreEqual('beginend;', TAtlasEventMap.Skeleton('begin' + #10 + '  { a }' + #10 + '  (* b *) // c' + #10 +
    'end;'));
  Assert.AreEqual('beginx:=1;end;', TAtlasEventMap.Skeleton('begin x := 1; end;'));
end;

procedure TAtlasEventMapTests.ManyHandlersStayLinear;
const
  cHandlers = 3000;
  cLimitMs = 1000;
var
  mText: TStringBuilder;
  mIndex: Integer;
  mHandlers: TArray<TAtlasEventHandler>;
  mWatch: TStopwatch;
begin
  // Großes Formular (Hänger-Bericht: rund 1 500 Komponenten): Die Rümpfe werden in einem Durchlauf gesucht, nicht
  // je Handler über die ganze Unit.
  mText := TStringBuilder.Create;
  try
    mText.Append('unit uGross;'#13#10'interface'#13#10'type'#13#10'  TfrmGross = class(TForm)'#13#10);
    for mIndex := 1 to cHandlers do
    begin
      mText.Append('    procedure Button' + IntToStr(mIndex) + 'Click(Sender: TObject);'#13#10);
    end;
    mText.Append('  end;'#13#10'implementation'#13#10);
    for mIndex := 1 to cHandlers do
    begin
      mText.Append('procedure TfrmGross.Button' + IntToStr(mIndex) + 'Click(Sender: TObject);'#13#10 +
        'begin'#13#10'  Close;'#13#10'end;'#13#10#13#10);
    end;
    mText.Append('end.'#13#10);
    mWatch := TStopwatch.StartNew;
    mHandlers := EventMapLogic.Handlers(mText.ToString, 'TfrmGross');
    mWatch.Stop;
  finally
    mText.Free;
  end;
  Assert.AreEqual(cHandlers, Integer(Length(mHandlers)));
  Assert.AreEqual(4, mHandlers[cHandlers - 1].Lines);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  mHandlers := nil;
end;

procedure TAtlasEventMapTests.LayoutGroupsInFirstOrder;
var
  mHeaders: TArray<string>;
  mItems: TArray<Integer>;
begin
  // Nach Handler: btnOkClick zweimal zugewiesen (Zahl in Klammern), beide Zeilen unter einer Überschrift.
  FRows := EventMapLogic.Sorted(FRows, TAtlasEventGroup.Handler);
  mItems := EventMapLogic.Layout(FRows, TAtlasEventGroup.Handler, '-', mHeaders);
  Assert.AreEqual('btnOkClick (2)', mHeaders[0]);
  Assert.AreEqual(-1, mItems[0]);
  Assert.AreEqual(0, mItems[1]);
  Assert.AreEqual(1, mItems[2]);
  Assert.AreEqual(-1, mItems[3]);
  Assert.AreEqual(Integer(Length(FRows) + Length(mHeaders)), Integer(Length(mItems)));
  // Nach Komponente: der Handler ohne Zuweisung steht unter der Überschrift ohne Gruppe.
  mItems := EventMapLogic.Layout(FRows, TAtlasEventGroup.Component, '-', mHeaders);
  Assert.AreEqual('btnOk|actOk|edtName|-|frmKunden', string.Join('|', mHeaders));
  mHeaders := nil;
  mItems := nil;
end;

procedure TAtlasEventMapTests.LargeFormRowsStayLinear;
const
  cButtons = 3000;
  cLimitMs = 500;
var
  mObjects: TArray<TAtlasFormObject>;
  mHandlers: TArray<TAtlasEventHandler>;
  mRows: TArray<TAtlasEventRow>;
  mHeaders: TArray<string>;
  mItems: TArray<Integer>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  // Hänger-Bericht #3431: 1 500 Buttons mit Handlern; Zeilen, Sortieren und Gruppieren waren quadratisch.
  SetLength(mObjects, cButtons);
  SetLength(mHandlers, cButtons);
  for mIndex := 0 to cButtons - 1 do
  begin
    mObjects[mIndex] := Default(TAtlasFormObject);
    mObjects[mIndex].Name := 'Button' + IntToStr(cButtons - mIndex);
    mObjects[mIndex].TypeName := 'TButton';
    mObjects[mIndex].Events := [TAtlasFormValue.Create('OnClick', 'Button' + IntToStr(mIndex) + 'Click')];
    mHandlers[mIndex] := Default(TAtlasEventHandler);
    mHandlers[mIndex].Name := 'Button' + IntToStr(mIndex) + 'Click';
    mHandlers[mIndex].Line := mIndex * 4;
    mHandlers[mIndex].Lines := 4;
    mHandlers[mIndex].IsEvent := True;
  end;
  mWatch := TStopwatch.StartNew;
  mRows := EventMapLogic.Rows(mObjects, mHandlers);
  mRows := EventMapLogic.Sorted(EventMapLogic.Filter(mRows, '', '', False), TAtlasEventGroup.Component);
  mItems := EventMapLogic.Layout(mRows, TAtlasEventGroup.Component, '-', mHeaders);
  mItems := EventMapLogic.Layout(EventMapLogic.Sorted(mRows, TAtlasEventGroup.Handler), TAtlasEventGroup.Handler,
    '-', mHeaders);
  mWatch.Stop;
  Assert.AreEqual(cButtons, Integer(Length(mRows)));
  Assert.AreEqual(1, mRows[0].UseCount);
  Assert.AreEqual(Ord(TAtlasEventFinding.None), Ord(mRows[0].Finding));
  Assert.AreEqual(2 * cButtons, Integer(Length(mItems)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  mObjects := nil;
  mHandlers := nil;
  mRows := nil;
  mHeaders := nil;
  mItems := nil;
end;

procedure TAtlasEventMapTests.HandlerRangeWithBlankLine;
var
  mLines: TAtlasHandlerLines;
begin
  // Zeilen ab 0: Deklaration in der Klasse, Rumpf samt der folgenden Leerzeile (davor steht schon eine).
  Assert.IsTrue(EventMapLogic.HandlerRange(cUnit, 'TfrmKunden', 'btnOkClick', mLines));
  Assert.AreEqual(9, mLines.Decl);
  Assert.AreEqual(25, mLines.First);
  Assert.AreEqual(30, mLines.Last);
  Assert.IsFalse(EventMapLogic.HandlerRange(cUnit, 'TfrmKunden', 'GibtEsNicht', mLines));
  Assert.AreEqual(-1, mLines.Decl);
end;

procedure TAtlasEventMapTests.MapsEventsForHosting;
var
  mMap: IAtlasEventMap;
  mRows, mSorted: TArray<TAtlasEventRow>;
  mHeaders: TArray<string>;
  mItems: TArray<Integer>;
  mLines: TAtlasHandlerLines;
begin
  mMap := TAtlasEventMap.Create;
  mRows := mMap.Rows(FormModelLogic.Parse(cDfm), mMap.Handlers(cUnit, 'TfrmKunden'));
  Assert.AreEqual(6, Integer(Length(mRows)));
  Assert.AreEqual(1, Integer(Length(mMap.Filter(mRows, '', 'OnClick', False))));
  Assert.AreEqual(1, Integer(Length(mMap.Filter(mRows, 'edt', 'OnExit', True))));
  mSorted := mMap.Sorted(mRows, TAtlasEventGroup.Handler);
  Assert.AreEqual('btnOk', mSorted[0].Component);
  Assert.AreEqual('actOk', mSorted[1].Component);
  Assert.AreEqual('btnOkClick', mMap.GroupKey(mSorted[0], TAtlasEventGroup.Handler));
  Assert.AreEqual('OnClick', mMap.GroupKey(mSorted[0], TAtlasEventGroup.Event));
  Assert.AreEqual('OnChange', mMap.Events(mRows)[0]);
  mItems := mMap.Layout(mSorted, TAtlasEventGroup.Handler, '-', mHeaders);
  Assert.AreEqual('btnOkClick (2)', mHeaders[0]);
  Assert.AreEqual(Integer(Length(mSorted) + Length(mHeaders)), Integer(Length(mItems)));
  Assert.IsTrue(mMap.HandlerRange(cUnit, 'TfrmKunden', 'edtNameChange', mLines));
  Assert.AreEqual(10, mLines.Decl);
  Assert.AreEqual(31, mLines.First);
end;

procedure TAtlasEventMapTests.WrappedHeadCountsAsHead;
const
  cWrapped =
    'type' + #13#10 +
    '  TfrmKunden = class(TForm)' + #13#10 +
    '    btnOk: TButton;' + #13#10 +
    '    procedure pnlMouseDown(Sender: TObject; Button: TMouseButton; // links' + #13#10 +
    '      Shift: TShiftState; X, Y: Integer);' + #13#10 +
    '    procedure FormShow(' + #13#10 +
    '      Sender: TObject);' + #13#10 +
    '  end;' + #13#10 +
    'implementation' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.pnlMouseDown(Sender: TObject; Button: TMouseButton; // links' + #13#10 +
    '  Shift: TShiftState; X, Y: Integer);' + #13#10 +
    'begin' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'procedure TfrmKunden.FormShow(' + #13#10 +
    '  Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  Close;' + #13#10 +
    'end;' + #13#10 +
    '' + #13#10 +
    'end.' + #13#10;
var
  mMap: TAtlasEventMap;
  mHandlers: TArray<TAtlasEventHandler>;
  mText: string;
begin
  mMap := TAtlasEventMap.Create;
  try
    mHandlers := mMap.Handlers(cWrapped, 'TfrmKunden');
    Assert.AreEqual(2, Integer(Length(mHandlers)));
    Assert.IsTrue(mHandlers[0].Empty, 'nur der Kopf ist umbrochen, der Rumpf ist leer');
    Assert.IsTrue(mHandlers[0].IsEvent);
    Assert.IsFalse(mHandlers[1].Empty);
    Assert.IsTrue(mHandlers[1].IsEvent, 'Sender steht in der zweiten Zeile');
    mText := RemoveHandler(mMap, cWrapped, 'TfrmKunden', 'pnlMouseDown');
    Assert.IsFalse(mText.Contains('TShiftState'), 'die ganze Deklaration ist weg');
    Assert.IsTrue(mText.Contains('    btnOk: TButton;' + #13#10 + '    procedure FormShow('));
    Assert.IsTrue(mText.Contains('implementation' + #13#10 + #13#10 + 'procedure TfrmKunden.FormShow('));
  finally
    mMap.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEventMapTests);

end.
