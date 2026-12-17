/// <summary>„Veraltete Aufrufe ersetzen …“ in der IDE: Quelltexte und Build-Meldungen an den Server geben und den
/// modalen Dialog zeigen.</summary>
/// <remarks>
/// „Veraltete Aufrufe ersetzen …“ (#568) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die Quelltexte des aktiven Projekts und die
///   Meldungen W1000/W1001/W1006 des letzten Builds an den Server geben (atlas.server.deprecatedUsages, im
///   Hintergrund) und danach den modalen Dialog (Atlas.IDE.Build.DeprecatedUsages.Hosting.Dialog) zeigen.
/// - „Alle ersetzen“ im Dialog geht über den Dienst Replace der Shell (Vorschau und Anwenden über IAtlasCodeEdits, ein
///   Rückgängig-Schritt je Datei). Danach prüft Execute neu, weil sich die Stellen verschoben haben.
/// - Eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg.
/// - Dienste reicht die Shell als TAtlasDeprecatedServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  TAtlasIdeDeprecatedUsages = class
  private class var
    FServices: TAtlasDeprecatedServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf von der Anfrage bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
  private
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    class procedure Finish(const AText: string); static;
    /// <summary>Gibt AText als Meldung aus; False ohne Meldungsdienst.</summary>
    class function Say(const AText: string): Boolean; static;
    /// <summary>Übernimmt die Antwort zur Anfrage ARequest, wenn sie noch gilt, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    class procedure AnswerArrived(ARequest: Integer; const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog mit der Antwort AAnswer.</summary>
    class procedure ShowDialog(const AAnswer: TAtlasDeprecatedAnswer); static;
    /// <summary>Gibt die Quelltexte des Projekts und die Meldungen des letzten Builds an den Server; ohne Quelltexte
    /// meldet es das.</summary>
    class procedure Start; static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasDeprecatedServices); static;
    /// <summary>Vergisst die Dienste; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Verwendungen suchen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Dialog,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts;

const
  cCommand = 'atlas.server.deprecatedUsages';
  /// <summary>Der Server prüft jede Quelltextdatei des Projekts mit allen Regeln wie im Editor; das dauert bei großen
  /// Projekten. Die Grenze gilt nur einer hängenden Verbindung.</summary>
  cTimeoutMs = 600000;

{ TAtlasIdeDeprecatedUsages }

class procedure TAtlasIdeDeprecatedUsages.Install(const AServices: TAtlasDeprecatedServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeDeprecatedUsages.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasDeprecatedServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
end;

class procedure TAtlasIdeDeprecatedUsages.Finish(const AText: string);
begin
  FBusy := False;
  Say(AText);
end;

class function TAtlasIdeDeprecatedUsages.Say(const AText: string): Boolean;
begin
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  Result := Assigned(FServices.Message);
  if Result then
  begin
    FServices.Message(AText);
  end;
end;

class procedure TAtlasIdeDeprecatedUsages.Execute;
begin
  if FInstalled and not FBusy then
  begin
    Start;
  end;
end;

class procedure TAtlasIdeDeprecatedUsages.Start;
var
  mFiles: TArray<string>;
  mMessages: TArray<TAtlasCompilerMessage>;
  mRequest: Integer;
begin
  mFiles := nil;
  mMessages := nil;
  if Assigned(FServices.Files) then
  begin
    mFiles := FServices.Files();
  end;
  if mFiles = nil then
  begin
    Say(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoFiles));
    Exit;
  end;
  if Assigned(FServices.Messages) then
  begin
    mMessages := FServices.Messages();
  end;
  if Assigned(FServices.Prepare) then
  begin
    FServices.Prepare();
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not (Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(mFiles, mMessages), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        AnswerArrived(mRequest, AAnswer);
      end)) then
  begin
    Finish(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoServer));
  end;
end;

class procedure TAtlasIdeDeprecatedUsages.AnswerArrived(ARequest: Integer; const AAnswer: string);
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if not FServices.Logic.Read(AAnswer, mAnswer) then
  begin
    Finish(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(mAnswer);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class procedure TAtlasIdeDeprecatedUsages.ShowDialog(const AAnswer: TAtlasDeprecatedAnswer);
var
  mDialog: TAtlasDeprecatedDialog;
  mAgain: Boolean;
  mName: string;
begin
  mName := '';
  if Assigned(FServices.ProjectName) then
  begin
    mName := FServices.ProjectName();
  end;
  mDialog := TAtlasDeprecatedDialog.CreateDialog(nil, mName, AAnswer);
  try
    mDialog.OnReplace := FServices.Replace;
    mDialog.OnJump := FServices.Jump;
    mDialog.ShowModal;
    mAgain := mDialog.ReplacedAny;
  finally
    mDialog.Free;
    FBusy := False;
  end;
  if mAgain and FInstalled then
  begin
    Say(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ReplacedNote));
    Start;
  end;
end;

end.
