/// <summary>Versuche einer Update-Prüfung: wiederholt nach einem Verbindungsfehler, innerhalb der
/// Gesamtfrist.</summary>
/// <remarks>
/// GitHub leitet die Versionsdatei auf seinen Dateispeicher um, und der setzt neue Verbindungen zeitweise zurück
/// (WinHTTP 12030). Ein neuer Versuch gelingt meist. Wie in AtlasUpdate.exe sind es höchstens drei; eine Antwort des
/// Servers, auch ein Fehlerstatus, wiederholt Atlas nicht.</remarks>
unit Atlas.Plugin.Updates.Internals.Attempts;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie ein Versuch endete: Done = gelungen; Refused = Antwort, die kein neuer Versuch ändert; Lost =
  /// Verbindungsfehler; Interrupted = Frist oder Abbruchsignal während des Versuchs.</summary>
  TAtlasUpdateAttemptEnd = (Done, Refused, Lost, Interrupted);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis eines Versuchs.</summary>
  TAtlasUpdateAttempt = record
    Ended: TAtlasUpdateAttemptEnd;
    /// <summary>Grund ohne Adresse; ohne Bedeutung bei Done.</summary>
    Error: string;
  end;

  TAtlasUpdateAttempts = class
  public const
    /// <summary>Höchstens so viele Versuche.</summary>
    cCount = 3;
    /// <summary>Pause vor einem neuen Versuch.</summary>
    cPauseMs = 1000;
  public
    /// <summary>Führt ATry aus, nach einem Verbindungsfehler nach einer Pause erneut, solange ADeadline dafür
    /// reicht.</summary>
    /// <remarks>APause wartet die angegebenen Millisekunden und liefert True bei einem Abbruch. Unterbricht die Frist
    /// oder das Abbruchsignal einen späteren Versuch, bleibt der Verbindungsfehler davor das Ergebnis, denn er nennt
    /// die Ursache.</remarks>
    class function Run(const ATry: TFunc<TAtlasUpdateAttempt>; const APause: TFunc<Cardinal, Boolean>;
      const ADeadline: TAtlasDeadline): TAtlasUpdateAttempt; static;
  end;

implementation

{ TAtlasUpdateAttempts }

class function TAtlasUpdateAttempts.Run(const ATry: TFunc<TAtlasUpdateAttempt>;
  const APause: TFunc<Cardinal, Boolean>; const ADeadline: TAtlasDeadline): TAtlasUpdateAttempt;
var
  mNext: TAtlasUpdateAttempt;
  mTries: Integer;
begin
  Result := ATry();
  mTries := 1;
  while (Result.Ended = TAtlasUpdateAttemptEnd.Lost) and (mTries < cCount) and
    (ADeadline.RemainingMs > cPauseMs) and not APause(cPauseMs) do
  begin
    mNext := ATry();
    Inc(mTries);
    if mNext.Ended = TAtlasUpdateAttemptEnd.Interrupted then
    begin
      Exit;
    end;
    Result := mNext;
  end;
end;

end.
