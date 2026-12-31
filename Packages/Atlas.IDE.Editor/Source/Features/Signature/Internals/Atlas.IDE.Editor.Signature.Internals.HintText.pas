/// <summary>Texte und Maße des Parameter-Hints ohne Fenster.</summary>
/// <remarks>
/// Name und Beschreibung des aktiven Parameters, Beschreibung der Methode, Pfadzeile der äußeren Aufrufe (#438),
/// Umbruch der Signatur, Lage des Hints und Text der Sprachausgabe (#447). Breiten misst der Aufrufer.</remarks>
unit Atlas.IDE.Editor.Signature.Internals.HintText;

interface

uses
  System.Types,
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureHintText = class
  public
    /// <summary>Name und Beschreibung des Parameters AParameter der Überladung ASignature, mit „optional,
    /// Standard …“ bei einem Standardwert (#441); Found = False ohne einen solchen Parameter.</summary>
    class function ParameterDoc(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer):
      TAtlasSignatureParameterDoc; static;
    /// <summary>Beschreibung der Überladung ASignature in einer Zeile (nur der erste Absatz); '' ohne.</summary>
    class function Summary(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string; static;
    /// <summary>Teile der Pfadzeile (#438): höchstens drei Ebenen samt dem gezeigten Aufruf, darüber „…“.</summary>
    class function CrumbParts(const AOuter: TArray<string>; const ACallName: string): TArray<string>; static;
    /// <summary>Zeilen des Labels ALabel als Bereiche (0-basiert, Stop exklusiv), umbrochen hinter „; “ auf
    /// AAvailable; Folgezeilen sind um AIndent schmaler.</summary>
    class function LabelLines(const ALabel: string; AAvailable, AIndent: Integer;
      const AWidth: TAtlasSignatureSpanWidth): TArray<TPoint>; static;
    /// <summary>Lage des Hints: unter (bzw. mit AAbove über) der Zeile AAnchor, passt er dort nicht in AArea, auf
    /// der anderen Seite; rechts nicht über den Rand.</summary>
    class function PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth, AHeight: Integer): TRect; static;
    /// <summary>Text der Sprachausgabe: Überladung ASignature, aktiver Parameter und, wenn nicht leer,
    /// Platzhalter-Zeile APlaceholder und Wertezeile AValues.</summary>
    class function Spoken(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer; const APlaceholder,
      AValues: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Localization.Strings;

/// <summary>Standardwert hinter „=“ im Parametertext, '' ohne.</summary>
function DefaultValueOf(const AText: string): string;
begin
  Result := '';
  if Pos('=', AText) > 0 then
  begin
    Result := Trim(Copy(AText, Pos('=', AText) + 1, MaxInt));
  end;
end;

/// <summary>Name aus dem Parametertext: ohne Standardwert, Typ und Modifizierer („const S: string = ''“ → „S“).
/// </summary>
function ParameterNameOf(const AText: string): string;
begin
  Result := Trim(AText);
  if Pos('=', Result) > 0 then
  begin
    Result := Trim(Copy(Result, 1, Pos('=', Result) - 1));
  end;
  if Pos(':', Result) > 0 then
  begin
    Result := Trim(Copy(Result, 1, Pos(':', Result) - 1));
  end;
  if LastDelimiter(' ', Result) > 0 then
  begin
    Result := Copy(Result, LastDelimiter(' ', Result) + 1, MaxInt);
  end;
end;

/// <summary>Beschreibung eines Parameters mit „optional, Standard …“; ADocumented = False ohne &lt;param&gt;
/// (der Text ist dann „nicht dokumentiert“).</summary>
function ParameterTextOf(const ADocumentation, ADefault: string; out ADocumented: Boolean): string;
begin
  Result := Trim(StringReplace(StringReplace(ADocumentation, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  ADocumented := Result <> '';
  if not ADocumented then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.DocUndocumented);
  end;
  if ADefault <> '' then
  begin
    Result := Result + ' · ' + TAtlasStrings.Fmt(TAtlasTextId.OptionalDefault, [ADefault]);
  end;
end;

/// <summary>Stellen, an denen ALabel umbrochen werden darf: hinter „; “ zwischen Parametern, zuletzt das
/// Ende.</summary>
function BreaksOf(const ALabel: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to Length(ALabel) - 1 do
  begin
    if (ALabel[mIndex] = ';') and (ALabel[mIndex + 1] = ' ') then
    begin
      Result := Result + [mIndex + 1];
    end;
  end;
  Result := Result + [Length(ALabel)];
end;

{ TAtlasSignatureHintText }

class function TAtlasSignatureHintText.ParameterDoc(const AHelp: TAtlasSignatureHelp; ASignature,
  AParameter: Integer): TAtlasSignatureParameterDoc;
var
  mSignature: TAtlasSignature;
  mText: string;
begin
  Result := Default(TAtlasSignatureParameterDoc);
  if (ASignature < 0) or (ASignature > High(AHelp.Signatures)) then
  begin
    Exit;
  end;
  mSignature := AHelp.Signatures[ASignature];
  if (AParameter < 0) or (AParameter > High(mSignature.Parameters)) then
  begin
    Exit;
  end;
  mText := mSignature.Parameters[AParameter].Text(mSignature.Label_);
  Result.Found := True;
  Result.Name := ParameterNameOf(mText);
  Result.Text := ParameterTextOf(mSignature.Parameters[AParameter].Documentation, DefaultValueOf(mText),
    Result.Documented);
end;

class function TAtlasSignatureHintText.Summary(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string;
var
  mText: string;
begin
  Result := '';
  if (ASignature < 0) or (ASignature > High(AHelp.Signatures)) then
  begin
    Exit;
  end;
  mText := StringReplace(AHelp.Signatures[ASignature].Documentation, #13, '', [rfReplaceAll]);
  // Nur der erste Absatz: Die Zeile soll die Methode kurz nennen.
  if Pos(#10#10, mText) > 0 then
  begin
    mText := Copy(mText, 1, Pos(#10#10, mText) - 1);
  end;
  Result := Trim(StringReplace(mText, #10, ' ', [rfReplaceAll]));
end;

class function TAtlasSignatureHintText.CrumbParts(const AOuter: TArray<string>;
  const ACallName: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  if Length(AOuter) > 2 then
  begin
    Result := Result + ['…'];
  end;
  for mIndex := Max(0, Length(AOuter) - 2) to High(AOuter) do
  begin
    if AOuter[mIndex] <> '' then
    begin
      Result := Result + [AOuter[mIndex]];
    end
    else
    begin
      Result := Result + ['…'];
    end;
  end;
  if ACallName <> '' then
  begin
    Result := Result + [ACallName];
  end
  else
  begin
    Result := Result + ['…'];
  end;
end;

class function TAtlasSignatureHintText.LabelLines(const ALabel: string; AAvailable, AIndent: Integer;
  const AWidth: TAtlasSignatureSpanWidth): TArray<TPoint>;
var
  mLineStart, mCandidate, mLast, mLimit: Integer;
begin
  Result := nil;
  mLineStart := 0;
  mLast := -1;
  mLimit := AAvailable;
  for mCandidate in BreaksOf(ALabel) do
  begin
    if (mLast >= 0) and (AWidth(mLineStart, mCandidate) > mLimit) then
    begin
      Result := Result + [Point(mLineStart, mLast)];
      mLineStart := mLast;
      mLimit := AAvailable - AIndent;
    end;
    mLast := mCandidate;
  end;
  Result := Result + [Point(mLineStart, Length(ALabel))];
end;

class function TAtlasSignatureHintText.PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth,
  AHeight: Integer): TRect;
begin
  if AAbove then
  begin
    Result := TRect.Create(Point(AAnchor.Left, AAnchor.Top - AHeight - 2), AWidth, AHeight);
  end
  else
  begin
    Result := TRect.Create(Point(AAnchor.Left, AAnchor.Bottom + 2), AWidth, AHeight);
  end;
  if Result.Bottom > AArea.Bottom then
  begin
    Result.SetLocation(Result.Left, AAnchor.Top - AHeight - 2);
  end;
  if Result.Top < AArea.Top then
  begin
    Result.SetLocation(Result.Left, AAnchor.Bottom + 2);
  end;
  if Result.Right > AArea.Right then
  begin
    Result.SetLocation(Max(AArea.Left, AArea.Right - AWidth), Result.Top);
  end;
end;

class function TAtlasSignatureHintText.Spoken(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer;
  const APlaceholder, AValues: string): string;
var
  mSignature: TAtlasSignature;
begin
  mSignature := AHelp.Signatures[ASignature];
  Result := mSignature.Label_;
  if (AParameter >= 0) and (AParameter <= High(mSignature.Parameters)) then
  begin
    Result := Result + '. ' + TAtlasStrings.Fmt(TAtlasTextId.AccessParameter, [AParameter + 1,
      mSignature.Parameters[AParameter].Text(mSignature.Label_)]);
  end;
  if APlaceholder <> '' then
  begin
    Result := Result + '. ' + APlaceholder;
  end;
  if AValues <> '' then
  begin
    Result := Result + '. ' + AValues;
  end;
end;

end.
