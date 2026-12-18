/// <summary>Datenquelle mit festen Einträgen, für Tests der Oberfläche ohne Server, wahlweise verzögert.</summary>
/// <remarks>
/// Datenquelle mit festen Einträgen (#408): für Tests der Oberfläche ohne
/// Server (#415) und für den Fall eines langsamen Providers (#409, #431). Mit
/// ADelayMs &gt; 0 liefert sie erst nach dieser Zeit und lässt sich solange abbrechen.</remarks>
unit Atlas.IDE.Editor.Completion.Providers.Fixed;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Internals.Async;

type
  TAtlasFixedCompletionProvider = class(TAtlasAsyncCompletionProvider)
  private
    FItems: TAtlasCompletionItems;
    FDelayMs: Cardinal;
    FIncomplete: Boolean;
  protected
    function Fetch(const AContext: TAtlasContext; AData: TObject; const ACancelled: TAtlasCancelledFunc;
      const AEmit: TAtlasEmitProc; out AState: TAtlasFetchState): TAtlasCompletionItems; override;
  public
    /// <summary>AIncomplete: meldet die Liste als gekürzt (#431).</summary>
    constructor Create(const AItems: TAtlasCompletionItems; ADelayMs: Cardinal; AIncomplete: Boolean); overload;
    /// <summary>Wie oben mit AIncomplete = False.</summary>
    constructor Create(const AItems: TAtlasCompletionItems; ADelayMs: Cardinal); overload;
    /// <summary>Wie oben ohne Verzögerung (ADelayMs = 0, AIncomplete = False).</summary>
    constructor Create(const AItems: TAtlasCompletionItems); overload;
  end;

implementation


uses
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TFixedText = (CompletionFixed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TFixedText] of string = (
    ('Vervollständigung (fest)'),
    ('Completion (fixed)'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TFixedText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;
{ TAtlasFixedCompletionProvider }

constructor TAtlasFixedCompletionProvider.Create(const AItems: TAtlasCompletionItems; ADelayMs: Cardinal;
  AIncomplete: Boolean);
begin
  inherited Create;
  Name := UiText(TFixedText.CompletionFixed);
  FItems := AItems;
  FDelayMs := ADelayMs;
  FIncomplete := AIncomplete;
end;

constructor TAtlasFixedCompletionProvider.Create(const AItems: TAtlasCompletionItems; ADelayMs: Cardinal);
begin
  Create(AItems, ADelayMs, False);
end;

constructor TAtlasFixedCompletionProvider.Create(const AItems: TAtlasCompletionItems);
begin
  Create(AItems, 0, False);
end;

const
  cPollMs = 5;

function TAtlasFixedCompletionProvider.Fetch(const AContext: TAtlasContext; AData: TObject;
  const ACancelled: TAtlasCancelledFunc; const AEmit: TAtlasEmitProc;
    out AState: TAtlasFetchState): TAtlasCompletionItems;
var
  mStart: UInt64;
begin
  AState := Default(TAtlasFetchState);
  AState.Incomplete := FIncomplete;
  mStart := TThread.GetTickCount64;
  while TThread.GetTickCount64 - mStart < FDelayMs do
  begin
    if ACancelled() then
    begin
      Exit(nil);
    end;
    TThread.Sleep(cPollMs);
  end;
  Result := FItems;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Completion.Providers.Fixed', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
