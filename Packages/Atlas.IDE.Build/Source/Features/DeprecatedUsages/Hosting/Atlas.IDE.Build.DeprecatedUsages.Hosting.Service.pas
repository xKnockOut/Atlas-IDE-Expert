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
/// - Dienste reicht die Shell als TAtlasDeprecatedServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasDeprecatedUsagesService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasDeprecatedServices;
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    procedure Finish(const AText: string);
    /// <summary>Gibt AText als Meldung aus; False ohne Meldungsdienst.</summary>
    function Say(const AText: string): Boolean;
    /// <summary>Übernimmt die Antwort zur noch gültigen Anfrage ARequest, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    procedure AnswerArrived(ARequest: Integer; const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog mit der Antwort AAnswer.</summary>
    procedure ShowDialog(const AAnswer: TAtlasDeprecatedAnswer);
    /// <summary>Gibt die Quelltexte des Projekts und die Meldungen des letzten Builds an den Server; ohne Quelltexte
    /// meldet es das.</summary>
    procedure Start;
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasDeprecatedServices);
    /// <summary>Verwendungen suchen und den Dialog zeigen.</summary>
    procedure Execute;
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

{ TAtlasDeprecatedUsagesService }

constructor TAtlasDeprecatedUsagesService.Create(const AServices: TAtlasDeprecatedServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasDeprecatedUsagesService.Forget;
begin
  FServices := Default(TAtlasDeprecatedServices);
end;

procedure TAtlasDeprecatedUsagesService.Finish(const AText: string);
begin
  Busy := False;
  Say(AText);
end;

function TAtlasDeprecatedUsagesService.Say(const AText: string): Boolean;
begin
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  Result := Assigned(FServices.Message);
  if Result then
  begin
    FServices.Message(AText);
  end;
end;

procedure TAtlasDeprecatedUsagesService.Execute;
begin
  if Ready then
  begin
    Start;
  end;
end;

procedure TAtlasDeprecatedUsagesService.Start;
var
  mSelf: IAtlasDialogFlow;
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
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not (Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(mFiles, mMessages), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        if mSelf.IsCurrent(mRequest) then
        begin
          AnswerArrived(mRequest, AAnswer);
        end;
      end)) then
  begin
    Finish(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoServer));
  end;
end;

procedure TAtlasDeprecatedUsagesService.AnswerArrived(ARequest: Integer; const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mAnswer: TAtlasDeprecatedAnswer;
begin
  if not FServices.Logic.Read(AAnswer, mAnswer) then
  begin
    Finish(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(mAnswer);
      end;
    end);
end;

procedure TAtlasDeprecatedUsagesService.ShowDialog(const AAnswer: TAtlasDeprecatedAnswer);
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
    Busy := False;
  end;
  if mAgain and not Closed then
  begin
    Say(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ReplacedNote));
    Start;
  end;
end;

end.
