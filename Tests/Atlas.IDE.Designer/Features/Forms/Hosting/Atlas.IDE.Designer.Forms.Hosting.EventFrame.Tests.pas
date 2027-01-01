unit Atlas.IDE.Designer.Forms.Hosting.EventFrame.Tests;

// Ereignis-Karte (#612): Die IDE legt den Frame über die Klasse aus GetFrameClass an
// (TCustomFrame.Create). Ohne DFM-Ressource bricht das mit EResNotFound ab und
// das Fenster öffnet nicht; zwei Frames am selben Besitzer dürfen sich nicht
// über den Namen aus der DFM stören.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasEventFrameTests = class
  public
    /// <summary>Anlegen wie die IDE: über die Frame-Klasse, mit Formular als Besitzer.</summary>
    [Test]
    procedure CreatesLikeTheIde;
    /// <summary>Zwei Frames am selben Besitzer: kein doppelter Name.</summary>
    [Test]
    procedure TwoFramesShareAnOwner;
    /// <summary>OnPainted erst, wenn das Fenster zu sehen ist: Daran wacht der ruhende Takt wieder auf, wenn
    /// ein Reiter, eine Leiste oder der Desktop das Fenster wieder zeigt.</summary>
    [Test]
    procedure PaintedOnlyWhenVisible;
    /// <summary>Gleiche Zeilen noch einmal: keine Nachricht an die Liste. Neufüllen kostete je Zeile mehrere, und
    /// jede läuft durch die Hooks aller Module (Hänger über 1 s beim Tippen in großen Formularen).</summary>
    [Test]
    procedure SameRowsTouchNothing;
    /// <summary>Nur die Zeilenzahl eines Handlers geändert: Einträge bleiben, die Spalte zeigt den neuen Wert.
    /// </summary>
    [Test]
    procedure ChangedRowUpdatesInPlace;
    /// <summary>F-25: Die Auswahl bleibt beim selben Ereignis und geht, wenn dort ein anderes steht.</summary>
    [Test]
    procedure SelectionFollowsTheEvent;
    /// <summary>F-25: Nach einer Ausnahme mitten im Füllen zeigt der nächste Lauf alle Zeilen richtig.</summary>
    [Test]
    procedure BrokenFillIsRepeatedCompletely;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.ComCtrls,
  Atlas.IDE.Designer.Forms.Contract.EventMap,
  Atlas.IDE.Designer.Forms.Hosting.EventFrame,
  Atlas.IDE.Designer.Forms.Hosting.TestLogic;

var
  ListMessages: Integer;
  ListHook: HHOOK;

/// <summary>Zählt Nachrichten, die Einträge einer Liste anlegen, ändern oder löschen, im Hauptthread.</summary>
function CountListMessages(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
var
  mMessage: UINT;
begin
  if ACode = HC_ACTION then
  begin
    mMessage := PCWPStruct(ALParam).message;
    if (mMessage = LVM_INSERTITEM) or (mMessage = LVM_SETITEM) or (mMessage = LVM_SETITEMTEXT) or
      (mMessage = LVM_DELETEITEM) or (mMessage = LVM_DELETEALLITEMS) then
    begin
      Inc(ListMessages);
    end;
  end;
  Result := CallNextHookEx(ListHook, ACode, AWParam, ALParam);
end;

function ListOf(AParent: TWinControl): TListView;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := 0;
  while (Result = nil) and (mIndex < AParent.ControlCount) do
  begin
    if AParent.Controls[mIndex] is TListView then
    begin
      Result := TListView(AParent.Controls[mIndex]);
    end
    else if AParent.Controls[mIndex] is TWinControl then
    begin
      Result := ListOf(TWinControl(AParent.Controls[mIndex]));
    end;
    Inc(mIndex);
  end;
end;

function EventRows(ACount: Integer): TArray<TAtlasEventRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Default(TAtlasEventRow);
    Result[mIndex].Component := 'Button' + IntToStr(mIndex);
    Result[mIndex].ClassName := 'TButton';
    Result[mIndex].Event := 'OnClick';
    Result[mIndex].Handler := 'Button' + IntToStr(mIndex) + 'Click';
    Result[mIndex].Lines := 3;
    Result[mIndex].UseCount := 1;
  end;
end;

function NoFinding(ARow: TAtlasEventRow): string;
begin
  Result := '';
end;

/// <summary>Frame mit Fenster auf AHost.</summary>
function NewFrame(AHost: TForm): TAtlasEventFrame;
begin
  AHost.SetBounds(0, 0, 400, 300);
  Result := TAtlasEventFrame.Create(AHost);
  Result.Logic := TestDesignerLogic;
  Result.Parent := AHost;
  Result.Align := alClient;
  AHost.HandleNeeded;
end;

{ TAtlasEventFrameTests }

procedure TAtlasEventFrameTests.CreatesLikeTheIde;
var
  mHost: TForm;
  mClass: TCustomFrameClass;
  mFrame: TCustomFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mClass := TAtlasEventFrame;
    mFrame := mClass.Create(mHost);
    mFrame.Parent := mHost;
    Assert.IsTrue(mFrame is TAtlasEventFrame);
    Assert.AreEqual('', mFrame.Name, 'Name aus der DFM zurückgesetzt');
    Assert.IsTrue(mFrame.ControlCount > 0, 'Steuerelemente im Code angelegt');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasEventFrameTests.TwoFramesShareAnOwner;
var
  mHost: TForm;
  mFirst, mSecond: TCustomFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFirst := TAtlasEventFrame.Create(mHost);
    mSecond := TAtlasEventFrame.Create(mHost);
    Assert.AreNotSame(mFirst, mSecond);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasEventFrameTests.PaintedOnlyWhenVisible;
var
  mHost: TForm;
  mFrame: TAtlasEventFrame;
  mCount: Integer;
  mBitmap: TBitmap;
begin
  mCount := 0;
  mHost := TForm.CreateNew(nil);
  try
    mHost.SetBounds(0, 0, 300, 300);
    mFrame := TAtlasEventFrame.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mFrame.OnPainted :=
      procedure
      begin
        Inc(mCount);
      end;
    mHost.HandleNeeded;
    Application.ProcessMessages;
    Assert.AreEqual(0, mCount, 'versteckt: nichts gezeichnet');
    // Zeichnen ohne Bildschirm: Der Testlauf startet versteckt, ein gezeigtes Formular bekäme dort kein WM_PAINT.
    mBitmap := TBitmap.Create;
    try
      mBitmap.SetSize(mHost.ClientWidth, mHost.ClientHeight);
      mFrame.PaintTo(mBitmap.Canvas, 0, 0);
    finally
      mBitmap.Free;
    end;
    Assert.IsTrue(mCount > 0, 'Liste gezeichnet, also zu sehen');
    mFrame.OnPainted := nil;
  finally
    mHost.Free;
  end;
end;

procedure TAtlasEventFrameTests.SameRowsTouchNothing;
var
  mHost: TForm;
  mFrame: TAtlasEventFrame;
  mRows: TArray<TAtlasEventRow>;
  mEvents: TArray<string>;
  mCount: Integer;
begin
  mRows := EventRows(200);
  mEvents := TArray<string>.Create('OnClick');
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    mCount := ListOf(mFrame).Items.Count;
    Assert.IsTrue(mCount >= Length(mRows), Format('Einträge: %d', [mCount]));
    ListMessages := 0;
    ListHook := SetWindowsHookEx(WH_CALLWNDPROC, @CountListMessages, 0, GetCurrentThreadId);
    try
      mFrame.ShowRows(mRows, mEvents, NoFinding);
    finally
      UnhookWindowsHookEx(ListHook);
      ListHook := 0;
    end;
    Assert.AreEqual(0, ListMessages, 'Einträge angelegt, geändert oder gelöscht');
    Assert.AreEqual(mCount, ListOf(mFrame).Items.Count);
  finally
    mHost.Free;
  end;
  mRows := nil;
  mEvents := nil;
end;

procedure TAtlasEventFrameTests.ChangedRowUpdatesInPlace;
var
  mHost: TForm;
  mFrame: TAtlasEventFrame;
  mList: TListView;
  mRows: TArray<TAtlasEventRow>;
  mEvents: TArray<string>;
  mFirst: TListItem;
  mCount, mIndex: Integer;
begin
  mRows := EventRows(50);
  mEvents := TArray<string>.Create('OnClick');
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    mList := ListOf(mFrame);
    mCount := mList.Items.Count;
    mFirst := mList.Items[0];
    mRows[7].Lines := 12;
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    Assert.AreEqual(mCount, mList.Items.Count);
    Assert.AreSame(mFirst, mList.Items[0], 'Einträge behalten');
    // Gruppiert nach Komponente steht davor eine gleichnamige Überschrift ohne Spalten.
    mIndex := 0;
    while (mIndex < mList.Items.Count) and
      ((mList.Items[mIndex].Caption <> 'Button7') or (mList.Items[mIndex].SubItems.Count = 0)) do
    begin
      Inc(mIndex);
    end;
    Assert.IsTrue(mIndex < mList.Items.Count, 'Zeile von Button7');
    Assert.AreEqual('12', mList.Items[mIndex].SubItems[3]);
  finally
    mHost.Free;
  end;
  mRows := nil;
  mEvents := nil;
end;

/// <summary>Platz der Zeile (nicht der gleichnamigen Überschrift) der Komponente AName; -1 ohne.</summary>
function ItemOf(AList: TListView; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to AList.Items.Count - 1 do
  begin
    if (AList.Items[mIndex].Caption = AName) and (AList.Items[mIndex].SubItems.Count > 0) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasEventFrameTests.SelectionFollowsTheEvent;
var
  mHost: TForm;
  mFrame: TAtlasEventFrame;
  mList: TListView;
  mRows: TArray<TAtlasEventRow>;
  mEvents: TArray<string>;
begin
  mRows := EventRows(5);
  mEvents := TArray<string>.Create('OnClick');
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    mList := ListOf(mFrame);
    mList.Items[ItemOf(mList, 'Button2')].Selected := True;
    mRows[2].Lines := 12;
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    Assert.IsNotNull(mList.Selected, 'nur die Zeilenzahl ist anders');
    Assert.AreEqual('Button2', mList.Selected.Caption);
    // Eigenes Array: Das gezeigte teilt sich der Frame mit dem Test.
    mRows := Copy(mRows);
    mRows[2].Component := 'Edit2';
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    Assert.IsTrue(ItemOf(mList, 'Edit2') >= 0, 'neue Zeile steht in der Liste');
    Assert.IsTrue(mList.Selected = nil, 'anderes Ereignis an derselben Stelle');
  finally
    mHost.Free;
  end;
  mRows := nil;
  mEvents := nil;
end;

procedure TAtlasEventFrameTests.BrokenFillIsRepeatedCompletely;
var
  mHost: TForm;
  mFrame: TAtlasEventFrame;
  mList: TListView;
  mRows, mOther: TArray<TAtlasEventRow>;
  mEvents: TArray<string>;
  mRaised: Boolean;
begin
  mRows := EventRows(5);
  mOther := EventRows(5);
  mOther[0].Lines := 99;
  mEvents := TArray<string>.Create('OnClick');
  mRaised := False;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    mList := ListOf(mFrame);
    try
      mFrame.ShowRows(mOther, mEvents,
        function(ARow: TAtlasEventRow): string
        begin
          Result := '';
          if ARow.Component = 'Button3' then
          begin
            raise EInvalidOpException.Create('Probe');
          end;
        end);
    except
      on EInvalidOpException do
      begin
        mRaised := True;
      end;
    end;
    Assert.IsTrue(mRaised, 'Füllen abgebrochen');
    mFrame.ShowRows(mRows, mEvents, NoFinding);
    Assert.AreEqual('3', mList.Items[ItemOf(mList, 'Button0')].SubItems[3], 'Zeile aus dem abgebrochenen Lauf');
  finally
    mHost.Free;
  end;
  mRows := nil;
  mOther := nil;
  mEvents := nil;
end;

end.
