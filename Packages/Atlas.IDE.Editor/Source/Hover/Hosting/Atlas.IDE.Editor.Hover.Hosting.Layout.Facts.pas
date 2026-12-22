/// <summary>Zusatzabschnitte des Hover-Tooltips ohne VCL: Typargumente, Wirkungen, Ereignis-Handler und „Kann
/// auslösen“.</summary>
/// <remarks>
/// Zusatzabschnitte des Hover-Tooltips ohne VCL (Daten in TAtlasHoverData.Facts):
///   - Typargumente (#2566): unter der Deklaration eine kleine, gedämpfte Zeile „T = TFinding, U = string · aus
///     FFindings: TObjectList&lt;TFinding&gt;“; Typen mit Fundort sind Verweise.
///   - Wirkungen (#3928): darunter „Wirkungen: blockiert (Datei-IO über LoadIndex → TFile.ReadAllBytes) · kein VCL“
///     und „Erste Stelle: Cache.pas:144“ mit der Stelle als Verweis.
///   - Verdrahtete Handler (#2592): „Verdrahtet:“, je Belegung „Formular  ListTests.OnSelectItem → ListTestsSelectItem
///     Datei.dfm:89“ bzw. „Code  FButton.OnClick := nil · wird gelöst in Datei.pas:57“; der Handler mit Rumpf ist ein
///     Verweis. Ohne Belegung „Kein Handler gefunden …“, dahinter „+ n weitere“.
///   - Kann auslösen (#2598): „Kann auslösen (bis Tiefe 3)“, je Ausnahme die Klasse (Verweis zur Fundstelle) und ihr
///     Weg bzw. ihre Fundstelle, höchstens TAtlasHoverFacts.cMaxRaisesShown Zeilen, dann „und n weitere“, darunter
///     die Grenzen („unvollständig: 2 virtuelle Aufrufe nicht verfolgt“).
/// Verweise tragen die Klickfläche Jump mit dem Index in Facts.Jumps; das Fenster springt wie bei einem Typ der
/// Deklaration (Klick: Hover des Ziels, Strg+Klick: Quelltext).</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Layout.Facts;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.Layout.DebugTree;

type
  /// <summary>Satzstufe für Typargumente, Wirkungen, Ereignis-Handler und „Kann auslösen“.</summary>
  TAtlasHoverFactsPainter = class(TAtlasHoverDebugPainter)
  private
    /// <summary>AText als Verweis auf AJump, ohne Fundort (AJump &lt; 0) als Text in ANoLinkColor.</summary>
    procedure JumpText(const AText: string; AJump: Integer; ANoLinkColor: TAtlasColor);
    /// <summary>Kleine Überschrift eines Abschnitts unter einer Linie.</summary>
    procedure FactHeading(const ACaption: string);
    /// <summary>Setzt eine Zeile des Ereignis-Abschnitts: Herkunft und Handler mit Sprung.</summary>
    procedure EventRow(const ABinding: TAtlasHoverEventBinding);
    /// <summary>Setzt eine Zeile von „Kann auslösen“: Ausnahmeklasse mit Sprung und Herkunft.</summary>
    procedure RaiseRow(const ARaise: TAtlasHoverRaise);
  protected
    /// <summary>Fließtext AText wortweise, damit er wie ein Block umbricht.</summary>
    procedure FlowWords(const AText: string; AColor: TAtlasColor);
    /// <summary>Zeile der Typargumente unter der Deklaration (#2566).</summary>
    procedure Bindings;
    /// <summary>Zeilen „Wirkungen“ und „Erste Stelle“ unter der Deklaration (#3928).</summary>
    procedure Effects;
    /// <summary>Abschnitt „Verdrahtet“ (#2592).</summary>
    procedure EventBindings;
    /// <summary>Abschnitt „Kann auslösen“ (#2598).</summary>
    procedure Raises;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout.Painter;

const
  /// <summary>Pascal-Schreibweise einer gelösten Belegung und Pfeil zum Handler (kein Oberflächentext).</summary>
  cClearedCode = ' := nil · ';
  cHandlerArrow = ' → ';

{ TAtlasHoverFactsPainter }

procedure TAtlasHoverFactsPainter.FlowWords(const AText: string; AColor: TAtlasColor);
var
  mStart, mIndex: Integer;
begin
  mStart := 1;
  for mIndex := 1 to Length(AText) do
  begin
    if (AText[mIndex] = ' ') or (mIndex = Length(AText)) then
    begin
      Flow(Copy(AText, mStart, mIndex - mStart + 1), AColor, False);
      mStart := mIndex + 1;
    end;
  end;
end;

procedure TAtlasHoverFactsPainter.JumpText(const AText: string; AJump: Integer; ANoLinkColor: TAtlasColor);
begin
  if AJump >= 0 then
  begin
    FlowLink(AText, FColors.Accent, TAtlasHoverHitKind.Jump, AJump);
  end
  else
  begin
    Flow(AText, ANoLinkColor, False);
  end;
end;

procedure TAtlasHoverFactsPainter.FactHeading(const ACaption: string);
begin
  HorizontalLine(FY);
  Inc(FY, Scale(cHoverLineGap));
  FX := FLeft;
  FRowHeight := 0;
  Flow(ACaption, FColors.Muted, True);
  EndFlow;
  Inc(FY, Scale(2));
end;

procedure TAtlasHoverFactsPainter.Bindings;
var
  mOldFont: TAtlasHoverFont;
  mIndex: Integer;
  mBinding: TAtlasHoverBinding;
begin
  if not FData.Facts.HasBindings then
  begin
    Exit;
  end;
  mOldFont := BeginLinkRow;
  for mIndex := 0 to High(FData.Facts.Bindings) do
  begin
    mBinding := FData.Facts.Bindings[mIndex];
    if mIndex > 0 then
    begin
      Flow(', ', FColors.Muted, False);
    end;
    Flow(mBinding.Name + ' = ', FColors.Muted, False);
    JumpText(mBinding.TypeName, mBinding.Jump, FColors.Text);
  end;
  if FData.Facts.BindingsOrigin <> '' then
  begin
    Flow(' · ', FColors.Muted, False);
    FlowWords(Format(FInput.Texts.Facts.BindingsFrom, [FData.Facts.BindingsOrigin]), FColors.Muted);
  end;
  EndLinkRow(mOldFont);
end;

procedure TAtlasHoverFactsPainter.Effects;
var
  mOldFont: TAtlasHoverFont;
begin
  if not FData.Facts.HasEffects then
  begin
    Exit;
  end;
  mOldFont := BeginLinkRow;
  Flow(FInput.Texts.Facts.Effects + ' ', FColors.Muted, True);
  FlowWords(FData.Facts.Effects.Summary, FColors.Text);
  if FData.Facts.Effects.Place <> '' then
  begin
    EndFlow;
    Flow(FInput.Texts.Facts.FirstSite + ' ', FColors.Muted, False);
    JumpText(FData.Facts.Effects.Place, FData.Facts.Effects.Jump, FColors.Text);
  end;
  EndLinkRow(mOldFont);
end;

procedure TAtlasHoverFactsPainter.EventRow(const ABinding: TAtlasHoverEventBinding);
var
  mTarget: string;
begin
  if ABinding.FromForm then
  begin
    Flow(FInput.Texts.Facts.Form + '  ', FColors.Muted, False);
  end
  else
  begin
    Flow(FInput.Texts.Facts.Code + '  ', FColors.Muted, False);
  end;
  mTarget := FData.Facts.Event;
  if ABinding.Component <> '' then
  begin
    mTarget := ABinding.Component + '.' + mTarget;
  end;
  Flow(mTarget, FColors.Text, False);
  if ABinding.Cleared then
  begin
    Flow(cClearedCode, FColors.Muted, False);
    FlowWords(Format(FInput.Texts.Facts.Cleared, [ABinding.PlaceText]), FColors.Muted);
  end
  else
  begin
    Flow(cHandlerArrow, FColors.Muted, False);
    JumpText(ABinding.Handler, ABinding.Jump, FColors.Text);
    Flow('  ' + ABinding.PlaceText, FColors.Muted, False);
  end;
  EndFlow;
end;

procedure TAtlasHoverFactsPainter.EventBindings;
var
  mOldFont: TAtlasHoverFont;
  mBinding: TAtlasHoverEventBinding;
begin
  if not FData.Facts.HasEvents then
  begin
    Exit;
  end;
  mOldFont := BeginLinkRow;
  FactHeading(FInput.Texts.Facts.Wired);
  if Length(FData.Facts.EventBindings) = 0 then
  begin
    FlowWords(FInput.Texts.Facts.NoHandler, FColors.Muted);
    EndFlow;
  end;
  for mBinding in FData.Facts.EventBindings do
  begin
    EventRow(mBinding);
  end;
  if FData.Facts.EventsOmitted > 0 then
  begin
    Flow(Format(FInput.Texts.Facts.MoreEvents, [FData.Facts.EventsOmitted]), FColors.Muted, False);
  end;
  EndLinkRow(mOldFont);
end;

procedure TAtlasHoverFactsPainter.RaiseRow(const ARaise: TAtlasHoverRaise);
var
  mDetail: string;
begin
  JumpText(ARaise.ExceptionClass, ARaise.Jump, FColors.Text);
  mDetail := ARaise.Detail(FInput.Texts.Facts.Rtl);
  if mDetail <> '' then
  begin
    Flow('  ', FColors.Muted, False);
    FlowWords(mDetail, FColors.Muted);
  end;
  EndFlow;
end;

procedure TAtlasHoverFactsPainter.Raises;
var
  mOldFont: TAtlasHoverFont;
  mIndex, mShown: Integer;
  mLimits: string;
begin
  if not FData.Facts.HasRaises then
  begin
    Exit;
  end;
  mOldFont := BeginLinkRow;
  FactHeading(Format(FInput.Texts.Facts.Raises, [FData.Facts.RaisesDepth]));
  mShown := Min(Length(FData.Facts.Raises), TAtlasHoverFacts.cMaxRaisesShown);
  for mIndex := 0 to mShown - 1 do
  begin
    RaiseRow(FData.Facts.Raises[mIndex]);
  end;
  if Length(FData.Facts.Raises) > mShown then
  begin
    Flow(Format(FInput.Texts.Facts.MoreRaises, [Length(FData.Facts.Raises) - mShown]), FColors.Muted, False);
    EndFlow;
  end;
  mLimits := FData.Facts.RaisesLimits(FInput.Texts.Facts.Incomplete, FInput.Texts.Facts.Virtuals,
    FInput.Texts.Facts.Pointers, FInput.Texts.Facts.Limit);
  FlowWords(mLimits, FColors.Warn);
  EndLinkRow(mOldFont);
end;

end.
