/// <summary>Gemeinsamer erster Schritt der Code-Aktionen, die Mitglieder herauslösen oder verschieben.</summary>
/// <remarks>
/// Gemeinsamer erster Schritt von „Interface extrahieren“ (#673), „Oberklasse
/// extrahieren“ (#674) und „Mitglied verschieben“ (#675): offene Puffer
/// schicken, Kandidaten vom Server holen (…prepare), den Dialog „Mitglieder
/// herauslösen“ zeigen und die Argumente der Code-Aktion um die Auswahl
/// ergänzen; eine Vorauswahl (Gliederung, #2578) hakt genau diese Mitglieder
/// an. Den zweiten Schritt (WorkspaceEdit holen, Vorschau, Übernehmen)
/// erledigt TAtlasIdeServerEdit.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit;

type
  /// <summary>Titel des Dialogs (und der Vorschau) zum Modell AModel.</summary>
  TAtlasClassExtractionTitle = reference to function(const AModel: IAtlasClassExtractionModel): string;

  /// <summary>Was nach dem Dialog für die Anwendung gebraucht wird.</summary>
  TAtlasClassExtractionChoice = record
    Title: string;
    /// <summary>Eingegebener Name (Interface bzw. Oberklasse), ohne Leerzeichen am Rand.</summary>
    Name: string;
    SourceClass: string;
    /// <summary>Argumente der Code-Aktion, ergänzt um die Auswahl.</summary>
    ApplyArguments: string;
  end;

  TAtlasIdeClassExtraction = class
  public
    /// <summary>APrepare liefert die Kandidaten (Arguments: Argumente der Code-Aktion); der Dialog trägt den Titel
    /// ATitle und hakt mit APreselect genau diese Mitglieder an (nil: Auswahl des Servers). False, wenn der Server
    /// scheitert (Meldung APrepare.Failed über AMessage) oder der Benutzer abbricht.</summary>
    class function Choose(ASession: TLspSession; const APrepare: TAtlasServerEditCommand;
      const ATitle: TAtlasClassExtractionTitle; const APreselect: TArray<string>; const AMessage: TProc<string>;
      out AChoice: TAtlasClassExtractionChoice): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtraction,
  System.JSON,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Internals.Services,
  Atlas.Text.Json;

/// <summary>Modell aus der Antwort auf APrepare (gezählte Referenz: gleich einem Interface zuweisen); False mit
/// Meldung, wenn der Server scheitert.</summary>
function FetchModel(ASession: TLspSession; const APrepare: TAtlasServerEditCommand; const AMessage: TProc<string>;
  out AModel: TAtlasClassExtractionModel): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AModel := nil;
  TAtlasIdeServerEdit.SyncOpenBuffers;
  try
    mAnswer := ASession.RunCommand(APrepare.Command, APrepare.Arguments, APrepare.TimeoutMs);
    try
      AModel := TAtlasClassExtractionModel.Create(TJsonRead.AsObject(mAnswer));
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(APrepare.Failed, [E.Message]));
    end;
  end;
end;

{ TAtlasIdeClassExtraction }

class function TAtlasIdeClassExtraction.Choose(ASession: TLspSession; const APrepare: TAtlasServerEditCommand;
  const ATitle: TAtlasClassExtractionTitle; const APreselect: TArray<string>; const AMessage: TProc<string>;
  out AChoice: TAtlasClassExtractionChoice): Boolean;
var
  mObject: TAtlasClassExtractionModel;
  mModel: IAtlasClassExtractionModel;
  mDialogs: IAtlasRefactoringDialogs;
begin
  AChoice := Default(TAtlasClassExtractionChoice);
  mDialogs := TAtlasRefactoringHost.Services.Dialogs;
  Result := (mDialogs <> nil) and FetchModel(ASession, APrepare, AMessage, mObject);
  if not Result then
  begin
    Exit;
  end;
  mModel := mObject;
  mObject.Preselect(APreselect);
  AChoice.Title := ATitle(mModel);
  AChoice.SourceClass := mModel.Source.SourceClass;
  Result := mDialogs.ExtractMembers(mModel, AChoice.Title) and
    TAtlasServerEdits.Appended(APrepare.Arguments, mObject.RequestJson, AChoice.ApplyArguments);
  AChoice.Name := Trim(mModel.Name);
end;

end.
