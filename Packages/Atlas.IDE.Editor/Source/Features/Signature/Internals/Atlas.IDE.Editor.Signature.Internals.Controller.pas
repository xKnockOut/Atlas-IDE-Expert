/// <summary>Ablauf des Parameter-Hints ohne Fenster: Signaturen, aktiver Parameter und gezeigte Überladung.</summary>
/// <remarks>
/// Ablauf des Parameter-Hints ohne Fenster (#436, #437): hält die Signaturen
/// eines Aufrufs, den aktiven Parameter und die gezeigte Überladung.
///   - Start: die vom Server gewählte Signatur, sonst die kürzeste, die zum
///     aktiven Parameter passt.
///   - Weitertippen: Übersteigt der aktive Parameter die gezeigte Signatur, wechselt
///     der Hint zur nächsten passenden (z. B. Format mit TFormatSettings). Von Hand
///     gewählte Überladungen (Alt+↑/↓) bleiben erreichbar, auch wenn sie nicht passen.
///   - Argumenttypen (#498): Meldet der Server, dass ein bisheriges Argument nicht zum Parametertyp passt
///     (TypeMismatch), passt die Überladung nicht, erscheint gedämpft und wird nicht vorgewählt. Die Zahl der
///     Argumente zählt weiter lokal.
///   - Platzhalter (#451): Ändert sich der Text im Aufruf einer Formatroutine, fragt der Editor neu; UpdateFormat
///     übernimmt nur die neue Zuordnung, Überladung und Parameter bleiben.</remarks>
unit Atlas.IDE.Editor.Signature.Internals.Controller;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Signature.Contract;

type

  TAtlasSignatureController = class(TInterfacedObject, IAtlasSignatureController)
  private
    FView: IAtlasSignatureView;
    FHelp: TAtlasSignatureHelp;
    FSignature: Integer;
    FParameter: Integer;
    FActive: Boolean;
    /// <summary>Passt die Signatur ASignature zum Parameter AParameter, nach Anzahl und ohne unverträglichen
    /// Typ?</summary>
    function Fits(ASignature, AParameter: Integer): Boolean;
    /// <summary>Kürzeste zu AParameter passende Signatur; gibt es keine, die längste.</summary>
    function FirstFitting(AParameter: Integer): Integer;
    /// <summary>Hint mit Signaturen, gezeigter Überladung und Parameter zeigen.</summary>
    procedure Update;
    /// <inheritdoc/>
    function GetActive: Boolean;
    /// <inheritdoc/>
    function GetHelp: TAtlasSignatureHelp;
  public
    /// <summary>AView zeigt den Hint.</summary>
    constructor Create(const AView: IAtlasSignatureView);
    /// <inheritdoc/>
    procedure Show(const AHelp: TAtlasSignatureHelp; AParameter: Integer);
    /// <inheritdoc/>
    procedure UpdateParameter(AParameter: Integer);
    /// <inheritdoc/>
    procedure UpdateFormat(const AFormat: TAtlasSignatureFormat);
    /// <inheritdoc/>
    procedure NextOverload;
    /// <inheritdoc/>
    procedure PreviousOverload;
    /// <inheritdoc/>
    procedure SelectOverload(AIndex: Integer);
    /// <summary>Passt der aktive Parameter zur Überladung AIndex (sonst gedämpft gezeigt)?</summary>
    function OverloadFits(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    procedure Close;
    /// <summary>Reicht ASignature für so viele Argumente (AParameter 0-basiert)? Nur die Anzahl: Der erste
    /// Parameter passt immer, auch bei leeren Klammern.</summary>
    class function CountFits(const ASignature: TAtlasSignature; AParameter: Integer): Boolean; static;
    /// <summary>Fehlerzustand (#439): Keine Überladung erlaubt so viele Argumente; Typen zählen nicht.</summary>
    class function TooManyArguments(const AHelp: TAtlasSignatureHelp; AParameter: Integer): Boolean; static;
    /// <inheritdoc/>
    property Active: Boolean read FActive;
    /// <summary>Gezeigte Überladung.</summary>
    property Signature: Integer read FSignature;
    /// <summary>Aktiver Parameter.</summary>
    property Parameter: Integer read FParameter;
    /// <inheritdoc/>
    property Help: TAtlasSignatureHelp read FHelp;
  end;

implementation

{ TAtlasSignatureController }

constructor TAtlasSignatureController.Create(const AView: IAtlasSignatureView);
begin
  inherited Create;
  FView := AView;
end;

function TAtlasSignatureController.GetActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasSignatureController.GetHelp: TAtlasSignatureHelp;
begin
  Result := FHelp;
end;

function TAtlasSignatureController.Fits(ASignature, AParameter: Integer): Boolean;
begin
  // Nach der Anzahl; ein Argument mit unverträglichem Typ passt nie (#498).
  Result := CountFits(FHelp.Signatures[ASignature], AParameter) and not FHelp.Signatures[ASignature].TypeMismatch;
end;

function TAtlasSignatureController.FirstFitting(AParameter: Integer): Integer;
var
  mIndex, mBest: Integer;
begin
  // Die kürzeste passende Signatur; gibt es keine, die längste.
  mBest := -1;
  for mIndex := 0 to High(FHelp.Signatures) do
  begin
    if Fits(mIndex, AParameter) and ((mBest < 0) or
      (Length(FHelp.Signatures[mIndex].Parameters) < Length(FHelp.Signatures[mBest].Parameters))) then
    begin
      mBest := mIndex;
    end;
  end;
  if mBest < 0 then
  begin
    for mIndex := 0 to High(FHelp.Signatures) do
    begin
      if (mBest < 0) or (Length(FHelp.Signatures[mIndex].Parameters) > Length(FHelp.Signatures[mBest].Parameters)) then
      begin
        mBest := mIndex;
      end;
    end;
  end;
  Result := mBest;
end;

procedure TAtlasSignatureController.Update;
begin
  FView.ShowSignature(FHelp, FSignature, FParameter);
end;

procedure TAtlasSignatureController.Show(const AHelp: TAtlasSignatureHelp; AParameter: Integer);
begin
  if AHelp.IsEmpty then
  begin
    Close;
    Exit;
  end;
  FHelp := AHelp;
  FParameter := AParameter;
  if (AHelp.ActiveSignature >= 0) and (AHelp.ActiveSignature <= High(AHelp.Signatures)) and
    Fits(AHelp.ActiveSignature, AParameter) then
  begin
    FSignature := AHelp.ActiveSignature;
  end
  else
  begin
    FSignature := FirstFitting(AParameter);
  end;
  FActive := True;
  Update;
end;

procedure TAtlasSignatureController.UpdateParameter(AParameter: Integer);
begin
  if not FActive or (AParameter = FParameter) then
  begin
    Exit;
  end;
  FParameter := AParameter;
  // Automatischer Wechsel nur, wenn die gezeigte Variante nicht mehr passt (#437).
  if not Fits(FSignature, AParameter) then
  begin
    FSignature := FirstFitting(AParameter);
  end;
  Update;
end;

procedure TAtlasSignatureController.UpdateFormat(const AFormat: TAtlasSignatureFormat);
begin
  if not FActive then
  begin
    Exit;
  end;
  FHelp.Format := AFormat;
  Update;
end;

procedure TAtlasSignatureController.NextOverload;
begin
  if not FActive or (Length(FHelp.Signatures) < 2) then
  begin
    Exit;
  end;
  FSignature := (FSignature + 1) mod Length(FHelp.Signatures);
  Update;
end;

procedure TAtlasSignatureController.PreviousOverload;
begin
  if not FActive or (Length(FHelp.Signatures) < 2) then
  begin
    Exit;
  end;
  FSignature := (FSignature + Length(FHelp.Signatures) - 1) mod Length(FHelp.Signatures);
  Update;
end;

procedure TAtlasSignatureController.SelectOverload(AIndex: Integer);
begin
  if not FActive or (AIndex < 0) or (AIndex > High(FHelp.Signatures)) or (AIndex = FSignature) then
  begin
    Exit;
  end;
  FSignature := AIndex;
  Update;
end;

function TAtlasSignatureController.OverloadFits(AIndex: Integer): Boolean;
begin
  Result := FActive and (AIndex >= 0) and (AIndex <= High(FHelp.Signatures)) and Fits(AIndex, FParameter);
end;

procedure TAtlasSignatureController.Close;
begin
  if not FActive then
  begin
    Exit;
  end;
  FActive := False;
  FHelp := Default(TAtlasSignatureHelp);
  FView.HideSignature;
end;

class function TAtlasSignatureController.CountFits(const ASignature: TAtlasSignature; AParameter: Integer): Boolean;
begin
  Result := (AParameter = 0) or (AParameter < Length(ASignature.Parameters));
end;

class function TAtlasSignatureController.TooManyArguments(const AHelp: TAtlasSignatureHelp;
  AParameter: Integer): Boolean;
var
  mSignature: TAtlasSignature;
begin
  Result := Length(AHelp.Signatures) > 0;
  for mSignature in AHelp.Signatures do
  begin
    if CountFits(mSignature, AParameter) then
    begin
      Exit(False);
    end;
  end;
end;

end.
