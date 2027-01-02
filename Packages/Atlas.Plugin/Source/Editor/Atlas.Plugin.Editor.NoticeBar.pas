/// <summary>Hinweisleiste im Editorfenster ohne Steuerelement: Inhalt, Lage der Knöpfe, Treffer und Tooltips.</summary>
/// <remarks>
/// Eine Zeile Text links, Knöpfe rechtsbündig in der Reihenfolge der Liste. Reicht die Breite nicht, steht die kurze
/// Fassung da bzw. wird der Text gekürzt; die Knöpfe bleiben. Das Steuerelement (Atlas.Vcl.Controls.NoticeBar) misst
/// die Texte und zeichnet; der Dienst dahinter liefert den Inhalt und nimmt die Klicks. Genutzt von den Leisten über
/// erzeugten Dateien (#3855) und der Merge-Risiken (#3637).</remarks>
unit Atlas.Plugin.Editor.NoticeBar;

interface

uses
  System.SysUtils,
  System.Types;

type
  /// <summary>Knopf einer Hinweisleiste.</summary>
  TAtlasNoticeButton = record
    Caption: string;
    /// <summary>Tooltip; '' ohne.</summary>
    Hint: string;
    /// <summary>Knopf mit Beschriftung und Tooltip.</summary>
    class function Create(const ACaption, AHint: string): TAtlasNoticeButton; static;
  end;

  /// <summary>Inhalt einer Hinweisleiste.</summary>
  TAtlasNoticeView = record
    /// <summary>Wofür der Hinweis steht (Dateiname); die Leiste gibt ihn beim Klick zurück.</summary>
    Key: string;
    Text: string;
    /// <summary>Kurze Fassung, wenn Text nicht neben die Knöpfe passt; '' = Text wird gekürzt.</summary>
    ShortText: string;
    /// <summary>Text in der Warnfarbe statt in der Akzentfarbe.</summary>
    Warning: Boolean;
    Buttons: TArray<TAtlasNoticeButton>;
    /// <summary>Gleicher Inhalt (dann ist nichts neu zu zeichnen)?</summary>
    function Same(const AOther: TAtlasNoticeView): Boolean;
  end;

  /// <summary>Klick auf Knopf AButton (Index im Inhalt) des Hinweises mit dem Schlüssel AKey.</summary>
  TAtlasNoticeClick = reference to procedure(const AKey: string; AButton: Integer);

  /// <summary>Größe der Leiste und Maße in Pixeln (schon an die Auflösung angepasst).</summary>
  TAtlasNoticeMetrics = record
    Width: Integer;
    Height: Integer;
    /// <summary>Rand links und rechts, auch innen im Knopf neben der Beschriftung.</summary>
    Pad: Integer;
    /// <summary>Abstand zwischen den Knöpfen und vor dem ersten.</summary>
    Gap: Integer;
    /// <summary>Einzug der Knöpfe oben und unten.</summary>
    Inset: Integer;
  end;

  /// <summary>Lage der Teile (Client).</summary>
  TAtlasNoticeLayout = record
  public const
    /// <summary>Kein Knopf (wie TAtlasEditorBar.cPartNone).</summary>
    cNoPart = -1;
  public
    /// <summary>Fläche je Knopf in der Reihenfolge des Inhalts.</summary>
    Buttons: TArray<TRect>;
    /// <summary>Fläche des Texts links vor den Knöpfen; leer, wenn kein Platz bleibt.</summary>
    Text: TRect;
    /// <summary>Was dort steht: der Text oder, wenn er nicht ganz hineinpasst, seine kurze Fassung.</summary>
    ShownText: string;
    /// <summary>Knöpfe rechtsbündig, der letzte ganz rechts, davor der Text; AWidthOf misst einen Text.</summary>
    class function Place(const AView: TAtlasNoticeView; const AMetrics: TAtlasNoticeMetrics;
      const AWidthOf: TFunc<string, Integer>): TAtlasNoticeLayout; static;
    /// <summary>Index des Knopfs am Punkt; cNoPart außerhalb.</summary>
    function PartAt(AX, AY: Integer): Integer;
    /// <summary>Tooltip zum Knopf APart von AView, sonst der ganze Text (die Leiste kann ihn kürzen).</summary>
    class function HintOf(const AView: TAtlasNoticeView; APart: Integer): string; static;
  end;

implementation

{ TAtlasNoticeButton }

class function TAtlasNoticeButton.Create(const ACaption, AHint: string): TAtlasNoticeButton;
begin
  Result.Caption := ACaption;
  Result.Hint := AHint;
end;

{ TAtlasNoticeView }

function TAtlasNoticeView.Same(const AOther: TAtlasNoticeView): Boolean;
var
  mIndex: Integer;
begin
  Result := (Key = AOther.Key) and (Text = AOther.Text) and (ShortText = AOther.ShortText) and
    (Warning = AOther.Warning) and (Length(Buttons) = Length(AOther.Buttons));
  for mIndex := 0 to High(Buttons) do
  begin
    Result := Result and (Buttons[mIndex].Caption = AOther.Buttons[mIndex].Caption) and
      (Buttons[mIndex].Hint = AOther.Buttons[mIndex].Hint);
  end;
end;

{ TAtlasNoticeLayout }

class function TAtlasNoticeLayout.Place(const AView: TAtlasNoticeView; const AMetrics: TAtlasNoticeMetrics;
  const AWidthOf: TFunc<string, Integer>): TAtlasNoticeLayout;
var
  mIndex, mRight, mTextRight, mWidth: Integer;
begin
  Result := Default(TAtlasNoticeLayout);
  SetLength(Result.Buttons, Length(AView.Buttons));
  mRight := AMetrics.Width - AMetrics.Pad;
  mTextRight := mRight;
  for mIndex := High(Result.Buttons) downto 0 do
  begin
    mWidth := AWidthOf(AView.Buttons[mIndex].Caption) + 2 * AMetrics.Pad;
    Result.Buttons[mIndex] := TRect.Create(mRight - mWidth, AMetrics.Inset, mRight, AMetrics.Height - AMetrics.Inset);
    mRight := mRight - mWidth - AMetrics.Gap;
    mTextRight := mRight;
  end;
  if mTextRight > AMetrics.Pad then
  begin
    Result.Text := TRect.Create(AMetrics.Pad, 0, mTextRight, AMetrics.Height);
  end;
  Result.ShownText := AView.Text;
  if (AView.ShortText <> '') and (AWidthOf(AView.Text) > Result.Text.Width) then
  begin
    Result.ShownText := AView.ShortText;
  end;
end;

function TAtlasNoticeLayout.PartAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := cNoPart;
  for mIndex := 0 to High(Buttons) do
  begin
    if Buttons[mIndex].Contains(TPoint.Create(AX, AY)) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasNoticeLayout.HintOf(const AView: TAtlasNoticeView; APart: Integer): string;
begin
  Result := AView.Text;
  if (APart >= 0) and (APart <= High(AView.Buttons)) then
  begin
    Result := AView.Buttons[APart].Hint;
  end;
end;

end.
