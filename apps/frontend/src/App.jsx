import React, { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import "./styles.css";

const apiBaseUrl = import.meta.env.VITE_API_BASE_URL || "";

function App() {
  const [status, setStatus] = useState("checking");

  useEffect(() => {
    if (!apiBaseUrl) {
      setStatus("set VITE_API_BASE_URL to call the API");
      return;
    }

    fetch(`${apiBaseUrl}/health`)
      .then((response) => response.json())
      .then((data) => setStatus(data.status))
      .catch(() => setStatus("unreachable"));
  }, []);

  return (
    <main>
      <section>
        <p className="eyebrow">CloudOps Learning</p>
        <h1>AWS infrastructure practice environment</h1>
        <p>
          Frontend on CloudFront, backend on ECS Fargate, database on private RDS,
          and operations through Terraform and GitHub Actions.
        </p>
        <dl>
          <div>
            <dt>API status</dt>
            <dd>{status}</dd>
          </div>
          <div>
            <dt>Environment</dt>
            <dd>{import.meta.env.MODE}</dd>
          </div>
        </dl>
      </section>
    </main>
  );
}

createRoot(document.getElementById("root")).render(<App />);
