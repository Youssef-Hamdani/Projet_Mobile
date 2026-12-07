import PencilKit
import SwiftUI

struct SignatureJournalView: View {
    let modele: JournalViewModel
    @Environment(\.dismiss) private var fermer
    // Garder la même toile UIKit pendant les recalculs de la vue pour préserver le tracé.
    @State private var toile = PKCanvasView()
    @State private var aTrace = false
    @State private var confirmerAnnulation = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Signez avec votre doigt dans la zone blanche.")
                    .font(.headline)
                ToileSignature(toile: toile) { trace in
                    if aTrace != trace {
                        aTrace = trace
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.35))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                Button("Effacer le tracé", systemImage: "eraser") {
                    toile.drawing = PKDrawing()
                    aTrace = false
                }
                .disabled(!aTrace)
                .accessibilityIdentifier("clearSignatureButton")
                Text("Une fois signé, le journal ne pourra plus être modifié.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let erreur = modele.erreur {
                    Text(erreur)
                        .foregroundStyle(.red)
                }
                Spacer(minLength: 0)
            }
            .padding()
            .navigationTitle("Signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        if aTrace {
                            confirmerAnnulation = true
                        } else {
                            fermer()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Signer") {
                        if modele.signer(toile.drawing) {
                            fermer()
                        }
                    }
                    .disabled(!aTrace)
                    .accessibilityIdentifier("confirmSignatureButton")
                }
            }
            .confirmationDialog(
                "Abandonner le tracé ?",
                isPresented: $confirmerAnnulation,
                titleVisibility: .visible
            ) {
                Button("Abandonner le tracé", role: .destructive) {
                    fermer()
                }
                Button("Continuer à signer", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(aTrace)
    }
}

private struct ToileSignature: UIViewRepresentable {
    let toile: PKCanvasView
    let traceChange: (Bool) -> Void

    func makeCoordinator() -> Coordinateur {
        Coordinateur(traceChange: traceChange)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        toile.overrideUserInterfaceStyle = .light
        toile.drawingPolicy = .anyInput
        toile.backgroundColor = .white
        toile.isScrollEnabled = false
        toile.bounces = false
        toile.tool = PKInkingTool(.pen, color: .black, width: 3)
        toile.isAccessibilityElement = true
        toile.accessibilityIdentifier = "signatureCanvas"
        toile.accessibilityLabel = "Zone de signature"
        toile.delegate = context.coordinator
        return toile
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        context.coordinator.traceChange = traceChange
    }

    final class Coordinateur: NSObject, PKCanvasViewDelegate {
        var traceChange: (Bool) -> Void
        init(traceChange: @escaping (Bool) -> Void) {
            self.traceChange = traceChange
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            traceChange(!canvasView.drawing.strokes.isEmpty)
        }
    }
}
