/// <summary>Marken der offenen Issues hinter dem Kopf einer Klasse oder Methode.</summary>
/// <remarks>
/// Offene Issues im Code (#2139): hinter der Zeile, deren Klasse oder Methode ein
/// offenes Issue nennt, steht je Issue eine Marke mit der Kennung, höchstens
/// cMaxMarks, danach „+n“. Zeichnet nur; welche Kennungen zu einer Zeile gehören, sagt
/// IAtlasIssueMentions. Die Marken sind Kennungen wie die im Quelltext
/// (TAtlasCodeLinkHit): Kurzvorschau, Strg+Klick und Menü kommen aus
/// Atlas.IDE.Tracker.Issues.Hosting.CodeLinks. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MentionMarks;

interface

uses
  System.Types,
  ToolsAPI.Editor,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkMarks;

type
  /// <summary>Zeichnet die Marken einer Zeile.</summary>
  TAtlasMentionMarks = class
  public const
    /// <summary>Höchstens so viele Kennungen je Zeile.</summary>
    cMaxMarks = 3;
  private const
    /// <summary>Anteil der Akzentfarbe an Rahmen und Füllung.</summary>
    cBorder = 0.3;
    cFill = 0.1;
    /// <summary>Abstand zweier Marken: dieser Teil der Zeilenhöhe.</summary>
    cGapPart = 4;
  public
    /// <summary>Marken für AKeys in der Zeile ARect von AContext mit dem Text ALine; AOwner belegt den Platz hinter
    /// dem Zeilenende. Ergebnis: die gezeichneten Kennungen.</summary>
    class function Paint(AOwner: TObject; const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const ALine: string; const AKeys: TArray<string>): TArray<TAtlasCodeLinkHit>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

/// <summary>Kennung AKey als Fund; AIndex unterscheidet die Marken einer Zeile von Funden im Quelltext.</summary>
function MatchOf(const AKey: string; AIndex: Integer): TAtlasIssueKeyMatch;
begin
  Result := Default(TAtlasIssueKeyMatch);
  Result.Character := -1 - AIndex;
  Result.Key := AKey;
  Result.Number := StrToIntDef(Copy(AKey, LastDelimiter('#-', AKey) + 1), 0);
end;

{ TAtlasMentionMarks }

class function TAtlasMentionMarks.Paint(AOwner: TObject; const ARect: TRect;
  const AContext: INTACodeEditorPaintContext; const ALine: string;
  const AKeys: TArray<string>): TArray<TAtlasCodeLinkHit>;
var
  mSlot: TAtlasLineEndSlot;
  mStyle: TAtlasLensPillStyle;
  mBack: TAtlasColor;
  mMark: TRect;
  mIndex, mShown: Integer;
begin
  Result := nil;
  mSlot := TAtlasLineEndSlot.Take(AOwner, AContext, ARect, ALine);
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, mSlot.Left, ARect.Top + 1);
  mStyle := TAtlasLensPillStyle.Create(TAtlasColors.ForBackground(mBack).Accent, mBack, cBorder, cFill, []);
  mShown := Min(Length(AKeys), cMaxMarks);
  mMark := TRect.Create(mSlot.Left, ARect.Top, mSlot.Left, ARect.Bottom);
  for mIndex := 0 to mShown - 1 do
  begin
    mMark := mSlot.Paint(ARect, AKeys[mIndex], mStyle);
    mSlot.Left := mMark.Right + ARect.Height div cGapPart;
    Result := Result + [TAtlasCodeLinkHit.Create(AContext, mMark, MatchOf(AKeys[mIndex], mIndex))];
  end;
  if Length(AKeys) > mShown then
  begin
    mMark := mSlot.Paint(ARect, '+' + IntToStr(Length(AKeys) - mShown), mStyle);
  end;
  mSlot.Done(mMark.Right);
end;

end.
