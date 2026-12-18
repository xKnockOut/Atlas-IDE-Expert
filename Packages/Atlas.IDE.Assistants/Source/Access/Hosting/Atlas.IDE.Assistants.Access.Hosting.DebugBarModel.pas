/// <summary>Leiste „KI-Assistent debuggt“ ohne Steuerelement: Beschriftung, Lage, Treffer und Tooltips der
/// Knöpfe.</summary>
/// <remarks>
/// Leiste „KI-Assistent debuggt“ (#1874) ohne Steuerelement (#3990): Beschriftung und Sichtbarkeit der Knöpfe, ihre
/// Lage rechtsbündig, die Fläche des Texts davor, Treffer und Tooltip je Stelle. Die Leiste
/// (Atlas.IDE.Assistants.Access.Hosting.DebugBarView) misst die Texte und zeichnet.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.DebugBarModel;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Assistants.Access.Contract.DebugBar;

type
  /// <summary>Fläche je Knopf (Client); leer, wenn er fehlt.</summary>
  TAtlasDebugBarRects = array[TAtlasAssistantDebugButton] of TRect;

  /// <summary>Größe der Leiste und Maße in Pixeln (schon an die Auflösung angepasst).</summary>
  TAtlasDebugBarMetrics = record
    Width: Integer;
    Height: Integer;
    /// <summary>Rand links und rechts, auch innen im Knopf neben dem Text.</summary>
    Pad: Integer;
    /// <summary>Abstand zwischen Knöpfen und vor dem ersten Knopf.</summary>
    Gap: Integer;
    /// <summary>Einzug der Knöpfe oben und unten.</summary>
    Inset: Integer;
  end;

  TAtlasDebugBarModel = class
  public const
    /// <summary>Keine Stelle (wie TAtlasEditorBar.cPartNone).</summary>
    cNoPart = -1;
  public
    /// <summary>Beschriftung des Knopfs AButton nach dem Stand AView.</summary>
    class function Caption(const AView: TAtlasAssistantDebugView; AButton: TAtlasAssistantDebugButton): string;
      static;
    /// <summary>„Pause“ immer, „Übernehmen“ nur mit eigener Sitzung des Assistenten.</summary>
    class function Shown(const AView: TAtlasAssistantDebugView; AButton: TAtlasAssistantDebugButton): Boolean; static;
    /// <summary>Knöpfe rechtsbündig, der letzte ganz rechts; AWidthOf misst einen Text.</summary>
    class function Place(const AView: TAtlasAssistantDebugView; const AMetrics: TAtlasDebugBarMetrics;
      const AWidthOf: TFunc<string, Integer>): TAtlasDebugBarRects; static;
    /// <summary>Knopf am Punkt als Ord; cNoPart außerhalb.</summary>
    class function PartAt(const ARects: TAtlasDebugBarRects; AX, AY: Integer): Integer; static;
    /// <summary>Tooltip der Stelle: der Knopf oder sonst der ganze Text.</summary>
    class function Hint(const AView: TAtlasAssistantDebugView; APart: Integer): string; static;
    /// <summary>Fläche des Texts links vor den Knöpfen; leer, wenn kein Platz bleibt.</summary>
    class function TextRect(const ARects: TAtlasDebugBarRects; const AMetrics: TAtlasDebugBarMetrics): TRect; static;
  end;

implementation

{ TAtlasDebugBarModel }

class function TAtlasDebugBarModel.Caption(const AView: TAtlasAssistantDebugView;
  AButton: TAtlasAssistantDebugButton): string;
begin
  if AButton = TAtlasAssistantDebugButton.Pause then
  begin
    Exit(AView.PauseCaption);
  end;
  Result := AView.TakeOverCaption;
end;

class function TAtlasDebugBarModel.Shown(const AView: TAtlasAssistantDebugView;
  AButton: TAtlasAssistantDebugButton): Boolean;
begin
  Result := (AButton = TAtlasAssistantDebugButton.Pause) or AView.CanTakeOver;
end;

class function TAtlasDebugBarModel.Place(const AView: TAtlasAssistantDebugView; const AMetrics: TAtlasDebugBarMetrics;
  const AWidthOf: TFunc<string, Integer>): TAtlasDebugBarRects;
var
  mButton: TAtlasAssistantDebugButton;
  mRight, mWidth: Integer;
begin
  mRight := AMetrics.Width - AMetrics.Pad;
  for mButton := High(TAtlasAssistantDebugButton) downto Low(TAtlasAssistantDebugButton) do
  begin
    Result[mButton] := TRect.Empty;
    if not Shown(AView, mButton) then
    begin
      Continue;
    end;
    mWidth := AWidthOf(Caption(AView, mButton)) + 2 * AMetrics.Pad;
    Result[mButton] := Rect(mRight - mWidth, AMetrics.Inset, mRight, AMetrics.Height - AMetrics.Inset);
    mRight := mRight - mWidth - AMetrics.Gap;
  end;
end;

class function TAtlasDebugBarModel.PartAt(const ARects: TAtlasDebugBarRects; AX, AY: Integer): Integer;
var
  mButton: TAtlasAssistantDebugButton;
begin
  for mButton := Low(TAtlasAssistantDebugButton) to High(TAtlasAssistantDebugButton) do
  begin
    if not ARects[mButton].IsEmpty and ARects[mButton].Contains(Point(AX, AY)) then
    begin
      Exit(Ord(mButton));
    end;
  end;
  Result := cNoPart;
end;

class function TAtlasDebugBarModel.Hint(const AView: TAtlasAssistantDebugView; APart: Integer): string;
begin
  case APart of
    Ord(TAtlasAssistantDebugButton.Pause):
      Result := AView.PauseHint;
    Ord(TAtlasAssistantDebugButton.TakeOver):
      Result := AView.TakeOverHint;
  else
    Result := AView.Text;
  end;
end;

class function TAtlasDebugBarModel.TextRect(const ARects: TAtlasDebugBarRects;
  const AMetrics: TAtlasDebugBarMetrics): TRect;
var
  mButton: TAtlasAssistantDebugButton;
  mRight: Integer;
begin
  mRight := AMetrics.Width;
  for mButton := Low(TAtlasAssistantDebugButton) to High(TAtlasAssistantDebugButton) do
  begin
    if not ARects[mButton].IsEmpty and (ARects[mButton].Left < mRight) then
    begin
      mRight := ARects[mButton].Left;
    end;
  end;
  Result := Rect(AMetrics.Pad, 0, mRight - AMetrics.Gap, AMetrics.Height);
  if Result.Right <= Result.Left then
  begin
    Result := TRect.Empty;
  end;
end;

end.
