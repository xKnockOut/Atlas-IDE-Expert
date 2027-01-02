/// <summary>Texte der Hänger-Sicherung: Benachrichtigung je Stufe auf Deutsch und Englisch, Protokollzeile.</summary>
/// <remarks>
/// Texte zu einem Urteil der Hänger-Sicherung (#4009): Titel und Text der Benachrichtigung, Beschriftungen ihrer Knöpfe
/// und die Zeile für atlas.log. Beide Stufen nennen die Schwelle; die Bremsung sagt, dass die Anzeige veraltet sein
/// kann. Ohne VCL.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts;

interface

uses
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Benachrichtigungen; Platzhalter wie Format.</summary>
  TAtlasHangGuardTextId = (BrakedTitle, BrakedFirst, BrakedSecond, OffTitle, OffText, CopyStack, NormalPace,
    Threshold, BookBraked, BookOff);
{$SCOPEDENUMS OFF}

  /// <summary>Texte zu einem Urteil der Hänger-Sicherung.</summary>
  TAtlasHangGuardTexts = class
  private
    /// <summary>Dauer aller Hänger von AVerdict, durch Komma getrennt.</summary>
    class function Durations(const AVerdict: TAtlasHangVerdict): string; static;
  public
    /// <summary>Text AId ohne Platzhalter (Knöpfe) in der Sprache der Oberfläche.</summary>
    class function Caption(AId: TAtlasHangGuardTextId): string; static;
    /// <summary>Titel der Benachrichtigung zu einer Bremsung bzw. Abschaltung.</summary>
    class function Title(const AVerdict: TAtlasHangVerdict): string; static;
    /// <summary>Text der Benachrichtigung; AThresholdMs = geltende Schwelle.</summary>
    class function Text(const AVerdict: TAtlasHangVerdict; AThresholdMs: Integer): string; static;
    /// <summary>Grund für das Stabilitätsbuch (#4016) zu einer Bremsung bzw. Abschaltung.</summary>
    class function Reason(const AVerdict: TAtlasHangVerdict): string; static;
    /// <summary>Zeile für atlas.log zu jedem gezählten Hänger.</summary>
    class function LogLine(const AVerdict: TAtlasHangVerdict): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Localization.Language;

const
  cTexts: array[TAtlasHangGuardTextId] of TAtlasUiText = (
    (De: '%s gebremst'; En: '%s slowed down'),
    (De: 'Hänger (%s) in „%s“: Takt von %d ms auf %d ms verlängert. Die Anzeige wird seltener aktualisiert und kann ' +
      'veraltet sein. Beim dritten Hänger innerhalb von %d Minuten wird die Funktion für diese Sitzung ' +
      'abgeschaltet. Es zählen Hänger ab %d ms.';
     En: 'Hang (%s) in "%s": interval extended from %d ms to %d ms. The display updates less often and may be out of ' +
      'date. After a third hang within %d minutes the feature is switched off for this session. Hangs of %d ms and ' +
      'more count.'),
    (De: 'Zweiter Hänger (%s) in „%s“: Takt von %d ms auf %d ms verlängert. Die Anzeige wird seltener aktualisiert ' +
      'und ' +
      'kann veraltet sein. Beim nächsten Hänger wird die Funktion für diese Sitzung abgeschaltet. Es zählen Hänger ' +
      'ab %d ms.';
     En: 'Second hang (%s) in "%s": interval extended from %d ms to %d ms. The display updates less often and may be ' +
      'out of date. After the next hang the feature is switched off for this session. Hangs of %d ms and more count.'),
    (De: '%s nach %d Hängern abgeschaltet'; En: '%s switched off after %d hangs'),
    (De: 'Die IDE stand %s in „%s“ (zuletzt %s). Die übrigen Atlas-Funktionen laufen weiter. Es zählen Hänger ab %d ' +
      'ms.';
     En: 'The IDE was stuck for %s in "%s" (last at %s). The other Atlas features keep running. Hangs of %d ms and ' +
      'more ' + 'count.'),
    (De: 'Stapel kopieren'; En: 'Copy stack'),
    (De: 'Normaler Takt'; En: 'Normal interval'),
    (De: 'Schwelle …'; En: 'Threshold …'),
    (De: 'gebremst nach Hänger (%s), Takt %d → %d ms'; En: 'slowed down after a hang (%s), interval %d → %d ms'),
    (De: 'abgeschaltet nach %d Hängern (%s)'; En: 'switched off after %d hangs (%s)'));
  cLogLine = 'Hänger-Sicherung: %s %d/%d (%s in %d min) → '; // german-ok: Protokollzeile
  cLogBraked = 'gebremst, Takt %d → %d ms'; // german-ok: Protokollzeile
  cLogCommand = 'Hänger-Sicherung: %s (%s) in einem Befehl des Benutzers → nur gezählt'; // german-ok: Protokollzeile
  cLogCounted = 'gezählt'; // german-ok: Protokollzeile
  cLogOff = 'abgeschaltet'; // german-ok: Protokollzeile

/// <summary>Text AId mit AArgs in der Sprache der Oberfläche.</summary>
function Fmt(AId: TAtlasHangGuardTextId; const AArgs: array of const): string;
begin
  Result := cTexts[AId].Fmt(AArgs);
end;

/// <summary>Dauer des letzten Hängers von AVerdict.</summary>
function LastDuration(const AVerdict: TAtlasHangVerdict): string;
begin
  Result := '';
  if AVerdict.Count > 0 then
  begin
    Result := TAtlasStabilityView.Duration(AVerdict.Durations[AVerdict.Count - 1]);
  end;
end;

{ TAtlasHangGuardTexts }

class function TAtlasHangGuardTexts.Durations(const AVerdict: TAtlasHangVerdict): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  mTexts := nil;
  SetLength(mTexts, AVerdict.Count);
  for mIndex := 0 to High(mTexts) do
  begin
    mTexts[mIndex] := TAtlasStabilityView.Duration(AVerdict.Durations[mIndex]);
  end;
  Result := string.Join(', ', mTexts);
end;

class function TAtlasHangGuardTexts.Caption(AId: TAtlasHangGuardTextId): string;
begin
  Result := cTexts[AId].Text;
end;

class function TAtlasHangGuardTexts.Title(const AVerdict: TAtlasHangVerdict): string;
var
  mName: string;
begin
  mName := TAtlasGuard.FeatureName(AVerdict.Feature);
  if AVerdict.Stage = TAtlasHangStage.SwitchedOff then
  begin
    Result := Fmt(TAtlasHangGuardTextId.OffTitle, [mName, AVerdict.Count]);
  end
  else
  begin
    Result := Fmt(TAtlasHangGuardTextId.BrakedTitle, [mName]);
  end;
end;

class function TAtlasHangGuardTexts.Text(const AVerdict: TAtlasHangVerdict; AThresholdMs: Integer): string;
var
  mName: string;
begin
  mName := TAtlasGuard.FeatureName(AVerdict.Feature);
  if AVerdict.Stage = TAtlasHangStage.SwitchedOff then
  begin
    Result := Fmt(TAtlasHangGuardTextId.OffText, [Durations(AVerdict), mName,
      FormatDateTime('hh":"nn', AVerdict.At), AThresholdMs]);
  end
  else if AVerdict.Count < TAtlasHangVerdict.cLimit - 1 then
  begin
    Result := Fmt(TAtlasHangGuardTextId.BrakedFirst, [LastDuration(AVerdict), mName, AVerdict.NormalMs,
      AVerdict.SlowMs, TAtlasHangVerdict.cWindowMinutes, AThresholdMs]);
  end
  else
  begin
    Result := Fmt(TAtlasHangGuardTextId.BrakedSecond, [LastDuration(AVerdict), mName, AVerdict.NormalMs,
      AVerdict.SlowMs, AThresholdMs]);
  end;
end;

class function TAtlasHangGuardTexts.Reason(const AVerdict: TAtlasHangVerdict): string;
begin
  if AVerdict.Stage = TAtlasHangStage.SwitchedOff then
  begin
    Result := Fmt(TAtlasHangGuardTextId.BookOff, [AVerdict.Count, Durations(AVerdict)]);
  end
  else
  begin
    Result := Fmt(TAtlasHangGuardTextId.BookBraked, [LastDuration(AVerdict), AVerdict.NormalMs, AVerdict.SlowMs]);
  end;
end;

class function TAtlasHangGuardTexts.LogLine(const AVerdict: TAtlasHangVerdict): string;
var
  mResult: string;
begin
  if AVerdict.Command then
  begin
    Exit(Format(cLogCommand, [TAtlasGuard.FeatureName(AVerdict.Feature), Durations(AVerdict)]));
  end;
  case AVerdict.Stage of
    TAtlasHangStage.Braked:
      mResult := Format(cLogBraked, [AVerdict.NormalMs, AVerdict.SlowMs]);
    TAtlasHangStage.SwitchedOff:
      mResult := cLogOff;
  else
    mResult := cLogCounted;
  end;
  Result := Format(cLogLine, [TAtlasGuard.FeatureName(AVerdict.Feature), AVerdict.Count, TAtlasHangVerdict.cLimit,
    Durations(AVerdict), TAtlasHangVerdict.cWindowMinutes]) + mResult;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts', cTexts);

end.
